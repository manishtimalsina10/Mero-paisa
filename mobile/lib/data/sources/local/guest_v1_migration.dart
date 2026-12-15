import '../../models/model_json.dart';
import '../../models/models.dart';
import 'local_snapshot.dart';

/// What the v1 -> v2 conversion did, for logging and tests.
class GuestV1MigrationReport {
  final int accounts;
  final int categories;
  final int transactions;

  /// Rows that could not be converted (bad amount, missing account or
  /// category), as `<kind> <id>: <reason>`. Normally empty.
  final List<String> skipped;

  const GuestV1MigrationReport({
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.skipped,
  });
}

class GuestV1MigrationResult {
  final LocalSnapshot snapshot;
  final GuestV1MigrationReport report;
  const GuestV1MigrationResult(this.snapshot, this.report);
}

final _uuidPattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
final _amountPattern = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

/// Converts the v1 offline-guest file (`guest_data.json`, written by
/// `core/local/guest_store.dart`) into the v2 [LocalSnapshot].
///
/// * Amounts: decimal strings ("1250.50") become paisa ints.
/// * Built-in categories: `local-system-<kind>-<name>` ids become the shared
///   UUID v5 `defaultCategoryId`, and transactions are re-pointed.
/// * Guest user: `guest-<uuid>` becomes a plain UUID.
/// * Accounts, custom categories and transactions keep their UUID v4 ids.
/// * Timestamps: v1 had only `created_at`; it also becomes `updatedAt`.
/// * Sync: records already uploaded by an interrupted "Sign in to sync"
///   (present in `sync_map`) are marked synced and their server ids kept in
///   `remoteIds`; everything else is pending.
GuestV1MigrationResult migrateGuestV1(Map<String, dynamic> v1, {required DateTime now}) {
  final nowUtc = now.toUtc();
  final snapshot = LocalSnapshot.empty();
  final skipped = <String>[];
  final idMap = <String, String>{}; // v1 id -> v2 id

  final syncMap = ((v1['sync_map'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String));
  SyncStatus statusOf(String v1Id) => syncMap.containsKey(v1Id) ? SyncStatus.synced : SyncStatus.pending;
  DateTime createdAt(Map<String, dynamic> row) {
    final raw = row['created_at'];
    return raw is String ? parseUtc(raw) : nowUtc;
  }

  List<Map<String, dynamic>> rows(String key) =>
      ((v1[key] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  // Categories: built-in ones get the shared fixed ids.
  for (final row in rows('categories')) {
    final oldId = row['id'] as String;
    final name = (row['name'] as String).trim();
    final kind = enumByName(CategoryKind.values, row['kind'], CategoryKind.expense);
    final isSystem = row['is_system'] == true;
    final id = isSystem ? defaultCategoryId(kind, name) : (_isUuid(oldId) ? oldId : newId());
    idMap[oldId] = id;
    final created = createdAt(row);
    snapshot.categories[id] = Category(
      id: id,
      name: name,
      kind: kind,
      isSystem: isSystem,
      isArchived: row['is_archived'] == true,
      createdAt: created,
      updatedAt: created,
      syncStatus: isSystem ? SyncStatus.synced : statusOf(oldId),
    );
  }
  snapshot.ensureDefaultCategories(nowUtc);

  for (final row in rows('accounts')) {
    final oldId = row['id'] as String;
    final opening = _paisa(row['opening_balance']);
    if (opening == null) {
      skipped.add('account $oldId: bad opening balance');
      continue;
    }
    final id = _isUuid(oldId) ? oldId : newId();
    idMap[oldId] = id;
    final created = createdAt(row);
    snapshot.accounts[id] = Account(
      id: id,
      name: (row['name'] as String).trim(),
      type: enumByName(AccountType.values, row['account_type'], AccountType.other),
      currency: row['currency'] as String? ?? 'NPR',
      openingBalancePaisa: opening,
      balancePaisa: opening,
      isArchived: row['is_archived'] == true,
      createdAt: created,
      updatedAt: created,
      syncStatus: statusOf(oldId),
    );
  }

  for (final row in rows('transactions')) {
    final oldId = row['id'] as String;
    final type = row['type'] == 'income' ? TxnType.income : TxnType.expense;
    final amount = _paisa(row['amount']);
    final accountId = idMap[row['account_id']];
    final categoryId = idMap[row['category_id']];
    final reason = amount == null || amount <= 0
        ? 'bad amount'
        : accountId == null
            ? 'unknown account'
            : categoryId == null
                ? 'unknown category'
                : null;
    if (reason != null) {
      skipped.add('transaction $oldId: $reason');
      continue;
    }
    final id = _isUuid(oldId) ? oldId : newId();
    idMap[oldId] = id;
    final created = createdAt(row);
    snapshot.transactions[id] = TxnRecord(
      id: id,
      type: type,
      amountPaisa: amount!,
      accountId: accountId!,
      categoryId: categoryId,
      description: row['description'] as String?,
      notes: row['notes'] as String?,
      date: parseIsoDate(row['transaction_date']),
      source: enumByName(TxnSource.values, row['source'], TxnSource.manual),
      createdAt: created,
      updatedAt: created,
      syncStatus: statusOf(oldId),
    );
  }

  final guestUser = (v1['guest_user'] as Map?)?.cast<String, dynamic>();
  if (v1['is_guest'] == true && guestUser != null) {
    final oldId = guestUser['id'] as String? ?? '';
    final stripped = oldId.startsWith('guest-') ? oldId.substring('guest-'.length) : oldId;
    final email = (guestUser['email'] as String?)?.trim();
    snapshot.session = AppSession.guest(UserProfile(
      id: _isUuid(stripped) ? stripped : newId(),
      fullName: guestUser['full_name'] as String? ?? 'Guest',
      email: email == null || email.isEmpty ? null : email,
      isGuest: true,
      language: enumByName(AppLanguage.values, guestUser['preferred_language'], AppLanguage.en),
      calendar: enumByName(
        AppCalendar.values,
        (guestUser['preferred_calendar'] as String?)?.toLowerCase(),
        AppCalendar.ad,
      ),
      theme: enumByName(ThemePreference.values, guestUser['theme'], ThemePreference.system),
      createdAt: nowUtc,
      updatedAt: nowUtc,
    ));
  }

  // Keep server ids of records already uploaded; drop v1's "archived:<id>"
  // markers (an archive is now just an update carried by updatedAt).
  for (final MapEntry(key: oldKey, value: serverId) in syncMap.entries) {
    if (oldKey.contains(':')) continue;
    final id = idMap[oldKey];
    if (id != null) snapshot.remoteIds[id] = serverId;
  }

  return GuestV1MigrationResult(
    snapshot,
    GuestV1MigrationReport(
      accounts: snapshot.accounts.length,
      categories: snapshot.categories.length,
      transactions: snapshot.transactions.length,
      skipped: skipped,
    ),
  );
}

bool _isUuid(String value) => _uuidPattern.hasMatch(value.toLowerCase());

/// "1250.5" -> 125050. Null if not a non-negative amount with <= 2 decimals.
int? _paisa(Object? raw) {
  final match = _amountPattern.firstMatch((raw?.toString() ?? '').trim());
  if (match == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return int.parse(match.group(1)!) * 100 + int.parse(fraction);
}
