import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'guest_v1_migration.dart';
import 'local_snapshot.dart';

/// The device's own copy of the user's data. The repositories (guest and
/// signed-in) read and write through this; nothing above it touches files.
abstract class LocalDataSource {
  /// A private copy of the current data; changing it changes nothing.
  Future<LocalSnapshot> read();

  /// Runs [change] on a working copy, saves it, then makes it current and
  /// notifies [watch]ers. If [change] throws (for example a validation
  /// error), nothing is saved and the error is rethrown. Writes never
  /// interleave.
  Future<T> write<T>(T Function(LocalSnapshot draft) change);

  /// Emits `query(current)` as soon as it is listened to, then after every
  /// [write] or [clear]. [query] must not modify the snapshot.
  Stream<T> watch<T>(T Function(LocalSnapshot snapshot) query);

  /// Removes everything stored on the device.
  Future<void> clear();

  Future<void> close();
}

/// [LocalDataSource] kept in one JSON file in the app's private documents
/// folder.
///
/// * Saves are atomic: the data is written to a temporary file that then
///   replaces the real one, so a crash mid-save never leaves half a file.
/// * On first open, an existing offline-guest file from earlier versions
///   (`guest_data.json`, format v1) is converted automatically, then renamed
///   to `guest_data.json.migrated` and never read again.
/// * A file that cannot be read is moved aside to `<file>.corrupt-<time>`
///   (kept, not deleted) and the app starts empty; see [recoveredBackupPath].
/// * A file written by a newer app version is never overwritten: every
///   operation fails with `UnsupportedLocalDataVersion` instead.
class FileLocalDataSource implements LocalDataSource {
  static const fileName = 'mero_paisa_local.json';
  static const legacyGuestFileName = 'guest_data.json';

  FileLocalDataSource({Future<Directory> Function()? directory, DateTime Function()? clock})
      : _directory = directory ?? getApplicationDocumentsDirectory,
        _clock = clock ?? DateTime.now,
        _initial = null;

  /// No file at all, for widget tests (their fake-async zone never completes
  /// real file I/O). Starts from [initialData] or empty.
  FileLocalDataSource.inMemory({LocalSnapshot? initialData, DateTime Function()? clock})
      : _directory = null,
        _clock = clock ?? DateTime.now,
        _initial = initialData;

  final Future<Directory> Function()? _directory;
  final DateTime Function() _clock;
  final LocalSnapshot? _initial;

  LocalSnapshot? _cache;
  Future<void> _queue = Future.value();
  /// Each committed snapshot, delivered synchronously inside the write, so
  /// every watcher sees every state, in order.
  final _changes = StreamController<LocalSnapshot>.broadcast(sync: true);

  /// Where an unreadable data file was moved, if that happened on open.
  String? recoveredBackupPath;

  /// What the v1 guest-file conversion did, if it ran on open.
  GuestV1MigrationReport? migrationReport;

  bool get _inMemory => _directory == null;

  @override
  Future<LocalSnapshot> read() => _serialized(() async => (await _load()).copy());

  @override
  Future<T> write<T>(T Function(LocalSnapshot draft) change) => _serialized(() async {
        final draft = (await _load()).copy();
        final result = change(draft);
        await _persist(draft);
        _cache = draft;
        _notify(draft);
        return result;
      });

  @override
  Stream<T> watch<T>(T Function(LocalSnapshot snapshot) query) {
    late final StreamController<T> controller;
    StreamSubscription<LocalSnapshot>? sub;

    void emit(LocalSnapshot snapshot) {
      if (controller.isClosed) return;
      try {
        controller.add(query(snapshot));
      } catch (error, stack) {
        controller.addError(error, stack);
      }
    }

    controller = StreamController<T>(
      onListen: () {
        // Current data first (queued, so it runs after writes already in
        // flight, whose own snapshots arrive through [_changes] before it).
        var initialSent = false;
        sub = _changes.stream.listen((snapshot) {
          if (initialSent) emit(snapshot);
        });
        _serialized(() async {
          final snapshot = await _load();
          initialSent = true;
          emit(snapshot);
        }).catchError((Object error, StackTrace stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        });
      },
      onCancel: () async {
        await sub?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> clear() => _serialized(() async {
        if (!_inMemory) {
          final file = await _file(fileName);
          if (await file.exists()) await file.delete();
        }
        final empty = LocalSnapshot.empty();
        _cache = empty;
        _notify(empty);
      });

  @override
  Future<void> close() async {
    await _queue;
    await _changes.close();
  }

  void _notify(LocalSnapshot snapshot) {
    if (!_changes.isClosed) _changes.add(snapshot);
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<File> _file(String name) async => File('${(await _directory!()).path}${Platform.pathSeparator}$name');

  Future<LocalSnapshot> _load() async {
    final cached = _cache;
    if (cached != null) return cached;
    if (_inMemory) return _cache = _initial?.copy() ?? LocalSnapshot.empty();

    final file = await _file(fileName);
    if (await file.exists()) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map) throw const FormatException('Not a JSON object');
        return _cache = LocalSnapshot.fromJson(decoded.cast<String, dynamic>());
      } on UnsupportedLocalDataVersion {
        rethrow; // never overwrite data from a newer app
      } catch (_) {
        recoveredBackupPath = await _moveAside(file);
      }
    }

    final legacy = await _file(legacyGuestFileName);
    if (await legacy.exists()) {
      GuestV1MigrationResult? result;
      try {
        final raw = await legacy.readAsString();
        if (raw.trim().isNotEmpty) {
          result = migrateGuestV1((jsonDecode(raw) as Map).cast<String, dynamic>(), now: _clock());
        }
      } catch (_) {
        // Unreadable old file: keep it aside rather than lose it.
        recoveredBackupPath = await _moveAside(legacy);
      }
      if (result != null) {
        // Save the converted copy first; only then retire the old file. If
        // the app dies in between, the next start finds the new file and
        // never reads the old one again.
        await _persist(result.snapshot);
        await legacy.rename('${legacy.path}.migrated');
        migrationReport = result.report;
        return _cache = result.snapshot;
      }
    }
    return _cache = LocalSnapshot.empty();
  }

  Future<String> _moveAside(File file) async {
    final backup = '${file.path}.corrupt-${_clock().millisecondsSinceEpoch}';
    await file.rename(backup);
    return backup;
  }

  Future<void> _persist(LocalSnapshot snapshot) async {
    if (_inMemory) return;
    final file = await _file(fileName);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(snapshot.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}
