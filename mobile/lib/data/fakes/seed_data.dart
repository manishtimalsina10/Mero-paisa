import '../models/models.dart';
import 'in_memory_database.dart';

/// Fixed ids for the demo accounts, so tests and screens can refer to them.
abstract final class SeedIds {
  static final cash = deterministicId('seed/account/cash');
  static final esewa = deterministicId('seed/account/esewa');
  static final khalti = deterministicId('seed/account/khalti');
  static final nabilBank = deterministicId('seed/account/nabil-bank');
}

/// Fills [db] with the built-in categories, four NPR accounts and a month
/// of realistic transactions dated relative to `db.clock()`.
///
/// Ids are deterministic (UUID v5), so the same seed always produces the
/// same records. Balances after seeding: Cash 3,870, eSewa 19,630.50,
/// Khalti 1,050, Nabil Bank 123,800 (all NPR).
void seedDemoData(InMemoryDatabase db, {AppSession? session}) {
  final now = db.now();
  final today = DateTime(db.clock().year, db.clock().month, db.clock().day);

  // Built-in categories, with the same fixed ids on every device.
  for (final MapEntry(key: kind, value: names) in kDefaultCategoryNames.entries) {
    for (final name in names) {
      final id = defaultCategoryId(kind, name);
      db.categories[id] = Category(
        id: id,
        name: name,
        kind: kind,
        isSystem: true,
        createdAt: now,
        updatedAt: now,
        syncStatus: SyncStatus.synced,
      );
    }
  }

  void account(String id, String name, AccountType type, int openingPaisa) {
    db.accounts[id] = Account(
      id: id,
      name: name,
      type: type,
      openingBalancePaisa: openingPaisa,
      balancePaisa: openingPaisa,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
    );
  }

  account(SeedIds.cash, 'Cash', AccountType.cash, 500000); // NPR 5,000
  account(SeedIds.esewa, 'eSewa', AccountType.esewa, 235050); // NPR 2,350.50
  account(SeedIds.khalti, 'Khalti', AccountType.khalti, 300000); // NPR 3,000
  account(SeedIds.nabilBank, 'Nabil Bank', AccountType.bank, 8500000); // NPR 85,000

  var n = 0;
  void txn(
    TxnType type,
    int rupees,
    String accountId, {
    String? category,
    String? toAccountId,
    required DateTime date,
    String? description,
    TxnSource source = TxnSource.manual,
    SyncStatus sync = SyncStatus.synced,
  }) {
    n++;
    final kind = type == TxnType.income ? CategoryKind.income : CategoryKind.expense;
    final created = now.subtract(Duration(minutes: 100 - n));
    final record = TxnRecord(
      id: deterministicId('seed/txn/$n'),
      type: type,
      amountPaisa: rupees * 100,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: category == null ? null : defaultCategoryId(kind, category),
      description: description,
      date: date,
      source: source,
      createdAt: created,
      updatedAt: created,
      syncStatus: sync,
    );
    db.transactions[record.id] = record;
  }

  final monthStart = DateTime(today.year, today.month, 1);
  DateTime daysAgo(int d) => today.subtract(Duration(days: d));

  txn(TxnType.income, 65000, SeedIds.nabilBank, category: 'Salary', date: monthStart, description: 'Monthly salary');
  txn(TxnType.expense, 18000, SeedIds.nabilBank, category: 'Rent', date: monthStart, description: 'Room rent, Baneshwor');
  txn(TxnType.transfer, 5000, SeedIds.nabilBank, toAccountId: SeedIds.esewa, date: daysAgo(6), description: 'Load eSewa');
  txn(TxnType.income, 12500, SeedIds.esewa, category: 'Freelancing', date: daysAgo(6), description: 'Logo design client');
  txn(TxnType.expense, 3200, SeedIds.nabilBank, category: 'Shopping', date: daysAgo(4), description: 'Bhatbhateni groceries');
  txn(TxnType.expense, 500, SeedIds.khalti, category: 'Bills', date: daysAgo(5), description: 'Ncell recharge');
  txn(TxnType.expense, 1450, SeedIds.khalti, category: 'Bills', date: daysAgo(3), description: 'NEA electricity bill');
  txn(TxnType.expense, 780, SeedIds.cash, category: 'Health', date: daysAgo(2), description: 'Pharmacy',
      source: TxnSource.voice);
  txn(TxnType.expense, 220, SeedIds.esewa, category: 'Transportation', date: daysAgo(1), description: 'Pathao ride',
      sync: SyncStatus.pending);
  txn(TxnType.expense, 350, SeedIds.cash, category: 'Food', date: today, description: 'Momo at Newa Lahana',
      sync: SyncStatus.failed);

  db.session = session ??
      AppSession.guest(UserProfile(
        id: deterministicId('seed/user/guest'),
        fullName: 'Guest',
        isGuest: true,
        createdAt: now,
        updatedAt: now,
      ));
}
