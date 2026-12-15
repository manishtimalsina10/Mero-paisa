import '../../models/models.dart';
import '../../repositories/repository_exception.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import '../../sources/remote/auth_remote.dart';
import '../../sources/remote/remote_errors.dart';
import '../../sources/remote/sync_remote.dart';
import '../session/pending_changes_uploader.dart';

/// Moves records between the device and the signed-in account.
///
/// The device is the source of truth for the screens: repositories only
/// write locally (status `pending`), and this engine later
/// * **uploads** every record that is not `synced`, oldest change first, so
///   the server sees the same order of balances the device validated;
/// * **downloads** the account's records and merges them in, never
///   overwriting a record that still has local changes.
///
/// Ids: the server makes its own ids. `LocalSnapshot.remoteIds` maps a local
/// id to the server id; a record that arrived from the server keeps the
/// server id as its local id. Built-in categories are matched by kind+name.
///
/// Errors:
/// * `network` (offline, timeout, 5xx) stops the run and leaves everything
///   pending for the next try; the error is rethrown.
/// * `SessionUnauthorized` stops the run and is rethrown.
/// * Any other rejection marks just that record `failed`, with the reason
///   in `LocalSnapshot.syncErrors`, and the run continues. Failed records
///   are retried on every run, and as soon as they are edited.
///
/// Transactions and transfers are created with the local id as the
/// `Idempotency-Key`, so a retried upload never adds a duplicate. Accounts
/// and categories have no such key on the server: before creating one, an
/// identical server record not yet linked to anything is adopted instead.
class SyncEngine implements PendingChangesUploader {
  SyncEngine({
    required LocalDataSource local,
    required SyncRemote remote,
    AuthRemote? auth,
    DateTime Function()? clock,
  })  : _localSource = local,
        _syncRemote = remote,
        _authRemote = auth,
        _clock = clock ?? DateTime.now;

  final LocalDataSource _localSource;
  final SyncRemote _syncRemote;
  final AuthRemote? _authRemote;
  final DateTime Function() _clock;

  Future<void> _queue = Future.value();

  DateTime _now() => _clock().toUtc();

  /// Runs jobs one at a time, in call order.
  Future<T> _exclusive<T>(Future<T> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<void> uploadPending() => _exclusive(_upload);

  /// Downloads the account's records (signed-in only).
  Future<void> download() => _exclusive(_download);

  /// Upload, then download.
  Future<void> syncNow() => _exclusive(() async {
        await _upload();
        await _download();
      });

  /// Anything waiting to be uploaded (not counting `failed` records, which
  /// wait for a retry or an edit).
  static bool hasPendingUploads(LocalSnapshot s) =>
      s.accounts.values.any((a) => a.syncStatus == SyncStatus.pending) ||
      s.categories.values.any((c) => !c.isSystem && c.syncStatus == SyncStatus.pending) ||
      s.transactions.values.any((t) => t.syncStatus == SyncStatus.pending) ||
      (s.sessionMode == SessionMode.signedIn && s.user?.syncStatus == SyncStatus.pending);

  // ==== upload ===============================================================

  Future<void> _upload() async {
    final serverAccounts = {for (final a in await _syncRemote.listAccounts()) a.id: a};
    final serverCategories = await _syncRemote.listCategories();
    await _localSource.write((d) => _linkBuiltInCategories(d, serverCategories));
    final serverCategoriesById = {for (final c in serverCategories) c.id: c};

    var snap = await _localSource.read();
    for (final account in _unsynced(snap.accounts.values, (a) => a.syncStatus, (a) => a.updatedAt)) {
      await _attempt(account.id, () => _uploadAccount(account, serverAccounts));
    }
    snap = await _localSource.read();
    final categories = snap.categories.values.where((c) => !c.isSystem);
    for (final category in _unsynced(categories, (c) => c.syncStatus, (c) => c.updatedAt)) {
      await _attempt(category.id, () => _uploadCategory(category, serverCategoriesById));
    }
    snap = await _localSource.read();
    for (final txn in _unsynced(snap.transactions.values, (t) => t.syncStatus, (t) => t.updatedAt)) {
      await _attempt(txn.id, () => _uploadTransaction(txn));
    }
    await _uploadPreferences();
  }

  static List<T> _unsynced<T>(Iterable<T> items, SyncStatus Function(T) status, DateTime Function(T) updatedAt) =>
      items.where((i) => status(i) != SyncStatus.synced).toList()..sort((a, b) => updatedAt(a).compareTo(updatedAt(b)));

  /// Runs one record's upload; a rejection marks only that record failed.
  Future<void> _attempt(String id, Future<void> Function() upload) async {
    try {
      await upload();
    } on SessionUnauthorized {
      rethrow;
    } on RepositoryException catch (e) {
      if (e.code == RepositoryErrorCode.network) rethrow;
      await _markFailed(id, e.message);
    }
  }

  Future<void> _markFailed(String id, String reason) => _localSource.write((d) {
        if (d.accounts[id] case final a?) d.accounts[id] = a.copyWith(syncStatus: SyncStatus.failed);
        if (d.categories[id] case final c?) d.categories[id] = c.copyWith(syncStatus: SyncStatus.failed);
        if (d.transactions[id] case final t?) d.transactions[id] = t.copyWith(syncStatus: SyncStatus.failed);
        d.syncErrors[id] = reason;
      });

  static RepositoryException _rejected(String message) =>
      RepositoryException(RepositoryErrorCode.validation, message);

  // ---- accounts ----

  Future<void> _uploadAccount(Account local, Map<String, Account> server) async {
    final serverId = (await _localSource.read()).remoteIds[local.id];
    if (local.isDeleted) {
      // The server has no account delete; archiving keeps its history.
      if (serverId != null && server[serverId]?.isArchived == false) await _syncRemote.archiveAccount(serverId);
      return _markSynced(local.id, local.updatedAt, serverId: serverId, removeIfDeleted: serverId == null);
    }
    if (serverId == null) {
      final linked = (await _localSource.read()).remoteIds.values.toSet();
      final match = server.values.where((s) =>
          !linked.contains(s.id) &&
          !s.isArchived &&
          s.name == local.name &&
          s.type == local.type &&
          s.openingBalancePaisa == local.openingBalancePaisa);
      final created = match.isNotEmpty ? match.first : await _syncRemote.createAccount(local);
      server[created.id] = created;
      await _localSource.write((d) => d.remoteIds[local.id] = created.id);
      if (local.isArchived) await _syncRemote.archiveAccount(created.id);
      return _markSynced(local.id, local.updatedAt, serverId: created.id);
    }
    final remote = server[serverId];
    if (remote == null) throw _rejected('This account no longer exists on the server.');
    if (remote.name != local.name || remote.type != local.type) {
      await _syncRemote.updateAccount(serverId, name: local.name, type: local.type);
    }
    if (local.isArchived && !remote.isArchived) await _syncRemote.archiveAccount(serverId);
    if (!local.isArchived && remote.isArchived) {
      throw _rejected("An archived account can't be restored once it is synced.");
    }
    await _markSynced(local.id, local.updatedAt, serverId: serverId);
  }

  // ---- categories ----

  Future<void> _uploadCategory(Category local, Map<String, Category> server) async {
    final serverId = (await _localSource.read()).remoteIds[local.id];
    if (local.isDeleted) {
      if (serverId != null && server[serverId]?.isArchived == false) await _syncRemote.archiveCategory(serverId);
      return _markSynced(local.id, local.updatedAt, serverId: serverId, removeIfDeleted: serverId == null);
    }
    if (serverId == null) {
      final linked = (await _localSource.read()).remoteIds.values.toSet();
      final match = server.values.where((s) =>
          !linked.contains(s.id) &&
          !s.isSystem &&
          !s.isArchived &&
          s.kind == local.kind &&
          s.name.toLowerCase() == local.name.toLowerCase());
      final created = match.isNotEmpty ? match.first : await _syncRemote.createCategory(local);
      server[created.id] = created;
      await _localSource.write((d) => d.remoteIds[local.id] = created.id);
      if (local.isArchived) await _syncRemote.archiveCategory(created.id);
      return _markSynced(local.id, local.updatedAt, serverId: created.id);
    }
    final remote = server[serverId];
    if (remote == null) throw _rejected('This category no longer exists on the server.');
    if (remote.name != local.name) await _syncRemote.updateCategory(serverId, name: local.name);
    if (local.isArchived && !remote.isArchived) await _syncRemote.archiveCategory(serverId);
    if (!local.isArchived && remote.isArchived) {
      throw _rejected("An archived category can't be restored once it is synced.");
    }
    await _markSynced(local.id, local.updatedAt, serverId: serverId);
  }

  // ---- transactions and transfers ----

  Future<void> _uploadTransaction(TxnRecord local) async {
    final snap = await _localSource.read();
    final serverId = snap.remoteIds[local.id];
    final isTransfer = local.type == TxnType.transfer;

    if (local.isDeleted) {
      if (serverId != null) {
        if (isTransfer) throw _rejected("A synced transfer can't be deleted.");
        await _syncRemote.deleteTransaction(serverId);
      }
      return _markSynced(local.id, local.updatedAt, serverId: serverId, removeIfDeleted: true);
    }

    String serverIdOf(String localId, String what) =>
        snap.remoteIds[localId] ?? (throw _rejected('Waiting for its $what to sync.'));
    final outgoing = local.copyWith(
      accountId: serverIdOf(local.accountId, 'account'),
      toAccountId: local.toAccountId == null ? null : serverIdOf(local.toAccountId!, 'account'),
      categoryId: local.categoryId == null ? null : serverIdOf(local.categoryId!, 'category'),
    );

    if (serverId == null) {
      final created = isTransfer
          ? await _syncRemote.createTransfer(outgoing, idempotencyKey: local.id)
          : await _syncRemote.createTransaction(outgoing, idempotencyKey: local.id);
      await _localSource.write((d) => d.remoteIds[local.id] = created.id);
      return _markSynced(local.id, local.updatedAt, serverId: created.id);
    }
    if (isTransfer) throw _rejected("A synced transfer can't be changed.");
    try {
      await _syncRemote.updateTransaction(serverId, outgoing);
      await _markSynced(local.id, local.updatedAt, serverId: serverId);
    } on RepositoryException catch (e) {
      if (e.code != RepositoryErrorCode.notFound) rethrow;
      // Deleted on the server (e.g. from another device) but edited here:
      // the edit wins, so add it again. The key differs from the first
      // upload's, which the server already used.
      final created = await _syncRemote.createTransaction(
        outgoing,
        idempotencyKey: '${local.id}@${local.updatedAt.microsecondsSinceEpoch}',
      );
      await _localSource.write((d) => d.remoteIds[local.id] = created.id);
      await _markSynced(local.id, local.updatedAt, serverId: created.id);
    }
  }

  /// Marks the record synced, unless it was edited again while uploading
  /// (then it stays pending for the next run).
  Future<void> _markSynced(String id, DateTime sentVersion, {String? serverId, bool removeIfDeleted = false}) =>
      _localSource.write((d) {
        d.syncErrors.remove(id);
        if (serverId != null) d.remoteIds[id] = serverId;
        void done<T>(Map<String, T> map, DateTime Function(T) updatedAt, bool Function(T) deleted, T Function(T) synced) {
          final current = map[id];
          if (current == null || updatedAt(current) != sentVersion) return;
          if (removeIfDeleted && deleted(current)) {
            map.remove(id);
            d.remoteIds.remove(id);
          } else {
            map[id] = synced(current);
          }
        }

        done<Account>(d.accounts, (a) => a.updatedAt, (a) => a.isDeleted, (a) => a.copyWith(syncStatus: SyncStatus.synced));
        done<Category>(d.categories, (c) => c.updatedAt, (c) => c.isDeleted, (c) => c.copyWith(syncStatus: SyncStatus.synced));
        done<TxnRecord>(
            d.transactions, (t) => t.updatedAt, (t) => t.isDeleted, (t) => t.copyWith(syncStatus: SyncStatus.synced));
      });

  // ---- profile ----

  /// Preferences changed offline. (The API has no endpoint for the name; it
  /// stays as the device has it.)
  Future<void> _uploadPreferences() async {
    final auth = _authRemote;
    final snap = await _localSource.read();
    final user = snap.user;
    if (auth == null || snap.sessionMode != SessionMode.signedIn || user == null) return;
    if (user.syncStatus == SyncStatus.synced) return;
    await auth.updatePreferences(language: user.language, calendar: user.calendar, theme: user.theme);
    await _localSource.write((d) {
      final current = d.user;
      if (current != null && current.updatedAt == user.updatedAt) {
        d.user = current.copyWith(syncStatus: SyncStatus.synced);
      }
    });
  }

  // ==== download =============================================================

  Future<void> _download() async {
    final start = await _localSource.read();
    final owner = start.user?.id;
    if (start.sessionMode != SessionMode.signedIn || owner == null) return;

    final accounts = await _syncRemote.listAccounts();
    final categories = await _syncRemote.listCategories();
    final transactions = await _syncRemote.listTransactions();
    final transfers = await _syncRemote.listTransfers();
    final now = _now();

    await _localSource.write((d) {
      // Signed out or switched account while downloading: drop the result.
      if (d.sessionMode != SessionMode.signedIn || d.user?.id != owner) return;
      _linkBuiltInCategories(d, categories);
      final localIdOf = {for (final e in d.remoteIds.entries) e.value: e.key};
      String link(String serverId) {
        final localId = localIdOf[serverId] ?? serverId;
        d.remoteIds[localId] = serverId;
        localIdOf[serverId] = localId;
        return localId;
      }

      /// A record with local changes (or deleted here) keeps the local copy.
      bool keepLocal(SyncStatus? status, bool deleted) => status != null && (status != SyncStatus.synced || deleted);

      for (final c in categories) {
        final id = link(c.id);
        final existing = d.categories[id];
        if (keepLocal(existing?.syncStatus, existing?.isDeleted ?? false)) continue;
        d.categories[id] = c.copyWith(
          id: id,
          name: c.isSystem ? (existing?.name ?? c.name) : c.name,
          createdAt: existing?.createdAt ?? now,
          updatedAt: existing?.updatedAt ?? now,
          syncStatus: SyncStatus.synced,
        );
      }
      for (final a in accounts) {
        final id = link(a.id);
        final existing = d.accounts[id];
        if (keepLocal(existing?.syncStatus, existing?.isDeleted ?? false)) continue;
        d.accounts[id] = a.copyWith(
          id: id,
          createdAt: existing?.createdAt ?? now,
          updatedAt: existing?.updatedAt ?? now,
          syncStatus: SyncStatus.synced,
        );
      }

      final seen = <String>{};
      for (final t in [...transactions, ...transfers]) {
        final account = localIdOf[t.accountId];
        final to = t.toAccountId == null ? null : localIdOf[t.toAccountId!];
        final category = t.categoryId == null ? null : localIdOf[t.categoryId!];
        if (account == null || (t.toAccountId != null && to == null) || (t.categoryId != null && category == null)) {
          continue; // refers to something the server didn't list
        }
        final id = link(t.id);
        seen.add(id);
        final existing = d.transactions[id];
        if (keepLocal(existing?.syncStatus, existing?.isDeleted ?? false)) continue;
        d.transactions[id] = t.copyWith(
          id: id,
          accountId: account,
          toAccountId: to,
          categoryId: category,
          source: existing?.source ?? t.source,
          createdAt: existing?.createdAt ?? now,
          updatedAt: existing?.updatedAt ?? now,
          syncStatus: SyncStatus.synced,
        );
      }
      // Synced here but gone from the server: deleted elsewhere.
      final gone = d.transactions.values
          .where((t) => t.syncStatus == SyncStatus.synced && d.remoteIds.containsKey(t.id) && !seen.contains(t.id))
          .map((t) => t.id)
          .toList();
      for (final id in gone) {
        d.transactions.remove(id);
        d.remoteIds.remove(id);
      }
    });
  }

  /// Links each local built-in category to the server's built-in with the
  /// same kind and name (the server's ids differ per installation).
  static void _linkBuiltInCategories(LocalSnapshot d, List<Category> server) {
    for (final c in server.where((c) => c.isSystem)) {
      final localId = defaultCategoryId(c.kind, c.name);
      d.remoteIds[localId] = c.id;
    }
  }
}
