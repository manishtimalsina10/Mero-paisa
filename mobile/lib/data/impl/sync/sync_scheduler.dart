import 'dart:async';

import '../../models/models.dart';
import '../../repositories/repository_exception.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import '../../sources/remote/remote_errors.dart';
import 'sync_engine.dart';

enum SyncPhase {
  /// Nothing waiting, or not signed in.
  idle,
  syncing,

  /// The last try couldn't reach the server; it retries by itself.
  offline,

  /// The last run failed for another reason; it retries by itself.
  error,
}

/// Decides *when* to sync, so screens never have to:
/// * right after the user signs in, and when [start] finds a signed-in
///   session (download the account's data);
/// * a moment after any local change that left records pending (several
///   quick edits are uploaded together);
/// * after a failure, again with growing delays (up to [maxRetryDelay]).
///
/// Only acts while signed in. A rejected session goes to [onUnauthorized]
/// (the session repository's `expireSession`).
class SyncScheduler {
  SyncScheduler({
    required SyncEngine engine,
    required LocalDataSource local,
    required Future<void> Function() onUnauthorized,
    this.debounce = const Duration(seconds: 2),
    this.firstRetryDelay = const Duration(seconds: 5),
    this.maxRetryDelay = const Duration(minutes: 5),
  })  : _syncEngine = engine,
        _localSource = local,
        _expireSession = onUnauthorized;

  final SyncEngine _syncEngine;
  final LocalDataSource _localSource;
  final Future<void> Function() _expireSession;
  final Duration debounce;
  final Duration firstRetryDelay;
  final Duration maxRetryDelay;

  StreamSubscription<LocalSnapshot>? _sub;
  Timer? _timer;
  Duration? _retryDelay;
  SessionMode? _lastMode;
  String? _lastUser;
  Future<void>? _running;
  bool _again = false;

  final _phases = StreamController<SyncPhase>.broadcast();
  SyncPhase _phase = SyncPhase.idle;
  SyncPhase get phase => _phase;
  Stream<SyncPhase> get phases => _phases.stream;

  /// The message of the last failure, for a "sync problem" hint.
  String? lastError;

  void start() {
    _sub ??= _localSource.watch((s) => s).listen(_onChange);
  }

  Future<void> stop() async {
    _timer?.cancel();
    await _sub?.cancel();
    _sub = null;
    await _phases.close();
  }

  void _onChange(LocalSnapshot s) {
    final signedIn = s.sessionMode == SessionMode.signedIn && s.user != null;
    final newSession = signedIn && (_lastMode != SessionMode.signedIn || _lastUser != s.user!.id);
    _lastMode = s.sessionMode;
    _lastUser = s.user?.id;
    if (!signedIn) {
      _timer?.cancel();
      _retryDelay = null;
      _setPhase(SyncPhase.idle);
      return;
    }
    if (newSession) {
      unawaited(syncNow());
    } else if (_running == null && _retryDelay == null && SyncEngine.hasPendingUploads(s)) {
      // (While a sync runs, its own writes land here too; it re-checks for
      // anything still pending when it finishes.)
      _schedule(debounce);
    }
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  /// Syncs now (e.g. pull-to-refresh). Calls made while a sync runs are
  /// folded into one follow-up run.
  Future<void> syncNow() {
    _timer?.cancel();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    var passes = 0;
    do {
      _again = false;
      final s = await _localSource.read();
      if (s.sessionMode != SessionMode.signedIn) return _setPhase(SyncPhase.idle);
      _setPhase(SyncPhase.syncing);
      try {
        await _syncEngine.syncNow();
        if (SyncEngine.hasPendingUploads(await _localSource.read())) _again = true;
        _retryDelay = null;
        lastError = null;
        _setPhase(SyncPhase.idle);
      } on SessionUnauthorized {
        _retryDelay = null;
        _setPhase(SyncPhase.idle);
        await _expireSession();
        return;
      } catch (e) {
        lastError = e is RepositoryException ? e.message : 'Sync failed.';
        final offline = e is RepositoryException && e.code == RepositoryErrorCode.network;
        _setPhase(offline ? SyncPhase.offline : SyncPhase.error);
        final next = _retryDelay == null ? firstRetryDelay : _retryDelay! * 2;
        _retryDelay = next > maxRetryDelay ? maxRetryDelay : next;
        _schedule(_retryDelay!);
        return;
      }
      // A few follow-up passes for edits made meanwhile; more waits for the
      // next change, so a record that never settles can't spin forever.
    } while (_again && ++passes < 3);
  }

  void _setPhase(SyncPhase p) {
    if (_phase == p) return;
    _phase = p;
    if (!_phases.isClosed) _phases.add(p);
  }
}
