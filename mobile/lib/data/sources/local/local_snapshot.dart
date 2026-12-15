import '../../models/models.dart';

/// Thrown when the stored file was written by a newer app version. The file
/// is left untouched so no data is lost by downgrading.
class UnsupportedLocalDataVersion implements Exception {
  final int found;
  const UnsupportedLocalDataVersion(this.found);

  @override
  String toString() =>
      'UnsupportedLocalDataVersion: data format $found is newer than ${LocalSnapshot.formatVersion}. Update the app.';
}

/// Everything stored on the device, in the shared data models.
///
/// Repositories receive a private working copy inside
/// `LocalDataSource.write`; changing it is safe and only becomes visible once
/// the write is saved. Snapshots handed to `watch` queries are read-only.
class LocalSnapshot {
  /// Stored-file format. v1 was `guest_data.json` (see guest_v1_migration.dart).
  static const formatVersion = 2;

  SessionMode sessionMode;

  /// Profile of the guest or signed-in user. Tokens are never stored here.
  UserProfile? user;
  final Map<String, Account> accounts;
  final Map<String, Category> categories;
  final Map<String, TxnRecord> transactions;

  /// Local id -> server id, for records the server knows under another id.
  final Map<String, String> remoteIds;

  /// Local id -> why the server rejected the record (its status is `failed`).
  final Map<String, String> syncErrors;

  LocalSnapshot({
    this.sessionMode = SessionMode.signedOut,
    this.user,
    Map<String, Account>? accounts,
    Map<String, Category>? categories,
    Map<String, TxnRecord>? transactions,
    Map<String, String>? remoteIds,
    Map<String, String>? syncErrors,
  })  : accounts = accounts ?? {},
        categories = categories ?? {},
        transactions = transactions ?? {},
        remoteIds = remoteIds ?? {},
        syncErrors = syncErrors ?? {};

  factory LocalSnapshot.empty() => LocalSnapshot();

  AppSession get session {
    final u = user;
    if (u == null) return const AppSession.signedOut();
    return switch (sessionMode) {
      SessionMode.signedOut => const AppSession.signedOut(),
      SessionMode.guest => AppSession.guest(u),
      SessionMode.signedIn => AppSession.signedIn(u),
    };
  }

  set session(AppSession value) {
    sessionMode = value.mode;
    user = value.user;
  }

  /// A working copy. Models are immutable, so copying the maps is enough.
  LocalSnapshot copy() => LocalSnapshot(
        sessionMode: sessionMode,
        user: user,
        accounts: Map.of(accounts),
        categories: Map.of(categories),
        transactions: Map.of(transactions),
        remoteIds: Map.of(remoteIds),
        syncErrors: Map.of(syncErrors),
      );

  /// Opening balance plus every non-deleted transaction touching [accountId].
  int balanceOf(String accountId) {
    final account = accounts[accountId];
    if (account == null) return 0;
    var balance = account.openingBalancePaisa;
    for (final t in transactions.values) {
      if (t.isDeleted) continue;
      if (t.accountId == accountId) balance += t.type == TxnType.income ? t.amountPaisa : -t.amountPaisa;
      if (t.type == TxnType.transfer && t.toAccountId == accountId) balance += t.amountPaisa;
    }
    return balance;
  }

  /// [account] with `balancePaisa` filled in from the transactions.
  Account withBalance(Account account) => account.copyWith(balancePaisa: balanceOf(account.id));

  /// Adds any missing built-in category, with its fixed UUID v5 id. Built-in
  /// categories exist on the server too, so they are marked synced.
  void ensureDefaultCategories(DateTime now) {
    for (final MapEntry(key: kind, value: names) in kDefaultCategoryNames.entries) {
      for (final name in names) {
        final id = defaultCategoryId(kind, name);
        categories.putIfAbsent(
          id,
          () => Category(
            id: id,
            name: name,
            kind: kind,
            isSystem: true,
            createdAt: now.toUtc(),
            updatedAt: now.toUtc(),
            syncStatus: SyncStatus.synced,
          ),
        );
      }
    }
  }

  factory LocalSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! int) throw const FormatException('Missing data format version');
    if (version > formatVersion) throw UnsupportedLocalDataVersion(version);
    if (version != formatVersion) throw FormatException('Unexpected data format version $version');

    List<Map<String, dynamic>> rows(String key) =>
        ((json[key] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final session = (json['session'] as Map?)?.cast<String, dynamic>();
    final user = (session?['user'] as Map?)?.cast<String, dynamic>();

    return LocalSnapshot(
      sessionMode: SessionMode.values.firstWhere(
        (m) => m.name == session?['mode'],
        orElse: () => SessionMode.signedOut,
      ),
      user: user == null ? null : UserProfile.fromJson(user),
      accounts: {for (final r in rows('accounts')) r['id'] as String: Account.fromJson(r)},
      categories: {for (final r in rows('categories')) r['id'] as String: Category.fromJson(r)},
      transactions: {for (final r in rows('transactions')) r['id'] as String: TxnRecord.fromJson(r)},
      remoteIds: ((json['remote_ids'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String)),
      syncErrors: ((json['sync_errors'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String)),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': formatVersion,
        'session': {'mode': sessionMode.name, 'user': user?.toJson()},
        'accounts': [for (final a in accounts.values) a.toJson()],
        'categories': [for (final c in categories.values) c.toJson()],
        'transactions': [for (final t in transactions.values) t.toJson()],
        'remote_ids': remoteIds,
        if (syncErrors.isNotEmpty) 'sync_errors': syncErrors,
      };
}
