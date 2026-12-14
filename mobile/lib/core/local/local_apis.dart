import 'package:uuid/uuid.dart';

import '../../features/accounts/data/accounts_api.dart';
import '../../features/accounts/domain/account.dart';
import '../../features/categories/data/categories_api.dart';
import '../../features/categories/domain/category.dart';
import '../../features/dashboard/data/dashboard_api.dart';
import '../../features/dashboard/domain/dashboard_summary.dart';
import '../../features/transactions/data/transactions_api.dart';
import '../../features/transactions/domain/transaction.dart';
import '../network/api_exception.dart';
import 'guest_store.dart';
import 'money.dart';

// On-device implementations of the data APIs used in offline guest mode.
// Each one `implements` the matching network API class, so providers can
// swap them in and every existing screen keeps working unchanged -- with
// zero network calls. Business rules mirror the backend's (non-negative
// balances, category must match the transaction type, at most 2 decimals).

String _now() => DateTime.now().toUtc().toIso8601String();

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Never _notFound(String what) => throw ApiException('$what not found', statusCode: 404);

Map<String, dynamic> _find(List<Map<String, dynamic>> rows, String id, String what) =>
    rows.firstWhere((r) => r['id'] == id, orElse: () => _notFound(what));

int _signedDelta(String type, int paisa) => type == 'income' ? paisa : -paisa;

void _applyDelta(Map<String, dynamic> account, int delta) {
  final next = parsePaisa(account['current_balance'] as String) + delta;
  if (next < 0) {
    throw ApiException("Insufficient balance in account '${account['name']}'", statusCode: 400);
  }
  account['current_balance'] = formatPaisa(next);
}

int _compareNewestFirst(Map<String, dynamic> a, Map<String, dynamic> b) {
  final byDate = (b['transaction_date'] as String).compareTo(a['transaction_date'] as String);
  if (byDate != 0) return byDate;
  return (b['created_at'] as String).compareTo(a['created_at'] as String);
}

class LocalAccountsApi implements AccountsApi {
  final GuestStore _store;
  LocalAccountsApi(this._store);

  @override
  Future<List<Account>> list({bool includeArchived = false}) => _store.read(
        (d) => d.accounts.where((a) => includeArchived || a['is_archived'] != true).map(Account.fromJson).toList(),
      );

  @override
  Future<Account> get(String id) => _store.read((d) => Account.fromJson(_find(d.accounts, id, 'Account')));

  @override
  Future<Account> create({required String name, required String accountType, required String openingBalance}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw const ApiException('Account name must be 1-100 characters.', statusCode: 422);
    }
    if (!accountTypeOptions.contains(accountType)) {
      throw const ApiException('Unknown account type.', statusCode: 422);
    }
    final opening = parsePaisa(openingBalance.isEmpty ? '0' : openingBalance, field: 'Opening balance');
    if (opening < 0) throw const ApiException('Opening balance cannot be negative.', statusCode: 422);

    return _store.write((d) {
      final row = {
        'id': const Uuid().v4(),
        'name': trimmed,
        'account_type': accountType,
        'opening_balance': formatPaisa(opening),
        'current_balance': formatPaisa(opening),
        'currency': 'NPR',
        'is_archived': false,
        'created_at': _now(),
      };
      d.accounts.add(row);
      return Account.fromJson(row);
    });
  }

  @override
  Future<Account> update(String id, {String? name}) => _store.write((d) {
        final row = _find(d.accounts, id, 'Account');
        if (name != null) {
          final trimmed = name.trim();
          if (trimmed.isEmpty || trimmed.length > 100) {
            throw const ApiException('Account name must be 1-100 characters.', statusCode: 422);
          }
          row['name'] = trimmed;
        }
        return Account.fromJson(row);
      });

  @override
  Future<void> archive(String id) => _store.write((d) => _find(d.accounts, id, 'Account')['is_archived'] = true);

  @override
  Future<TransactionPage> transactions(String id, {int page = 1}) =>
      LocalTransactionsApi(_store).list(accountId: id, page: page);
}

class LocalCategoriesApi implements CategoriesApi {
  final GuestStore _store;
  LocalCategoriesApi(this._store);

  @override
  Future<List<Category>> list({String? kind, bool includeArchived = false}) => _store.read((d) {
        final rows = d.categories
            .where((c) => (kind == null || c['kind'] == kind) && (includeArchived || c['is_archived'] != true))
            .toList()
          ..sort((a, b) {
            final byKind = (a['kind'] as String).compareTo(b['kind'] as String);
            if (byKind != 0) return byKind;
            final bySystem = (a['is_system'] == true ? 0 : 1).compareTo(b['is_system'] == true ? 0 : 1);
            if (bySystem != 0) return bySystem;
            return (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase());
          });
        return rows.map(Category.fromJson).toList();
      });

  @override
  Future<Category> create({required String name, required String kind}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw const ApiException('Category name must be 1-100 characters.', statusCode: 422);
    }
    if (kind != 'income' && kind != 'expense') {
      throw const ApiException('Category kind must be income or expense.', statusCode: 422);
    }
    return _store.write((d) {
      final duplicate = d.categories.any(
        (c) =>
            c['kind'] == kind &&
            c['is_archived'] != true &&
            (c['name'] as String).toLowerCase() == trimmed.toLowerCase(),
      );
      if (duplicate) throw const ApiException('A category with this name already exists', statusCode: 409);
      final row = {'id': const Uuid().v4(), 'name': trimmed, 'kind': kind, 'is_system': false, 'is_archived': false};
      d.categories.add(row);
      return Category.fromJson(row);
    });
  }

  @override
  Future<void> archive(String id) => _store.write((d) {
        final row = _find(d.categories, id, 'Category');
        if (row['is_system'] == true) {
          throw const ApiException('Default categories cannot be archived.', statusCode: 400);
        }
        row['is_archived'] = true;
      });
}

class LocalTransactionsApi implements TransactionsApi {
  final GuestStore _store;
  LocalTransactionsApi(this._store);

  @override
  Future<TransactionPage> list({
    String? accountId,
    String? categoryId,
    String? type,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? query,
    int page = 1,
    int pageSize = 20,
  }) =>
      _store.read((d) {
        final from = dateFrom == null ? null : _isoDate(dateFrom);
        final to = dateTo == null ? null : _isoDate(dateTo);
        final q = query?.trim().toLowerCase();
        final rows = d.transactions.where((t) {
          final date = t['transaction_date'] as String;
          return (accountId == null || t['account_id'] == accountId) &&
              (categoryId == null || t['category_id'] == categoryId) &&
              (type == null || t['type'] == type) &&
              (from == null || date.compareTo(from) >= 0) &&
              (to == null || date.compareTo(to) <= 0) &&
              (q == null || q.isEmpty || ((t['description'] as String?) ?? '').toLowerCase().contains(q));
        }).toList()
          ..sort(_compareNewestFirst);
        final start = ((page < 1 ? 1 : page) - 1) * pageSize;
        final items = rows.skip(start).take(pageSize).map(Transaction.fromJson).toList();
        return TransactionPage(items: items, total: rows.length);
      });

  @override
  Future<Transaction> get(String id) => _store.read((d) => Transaction.fromJson(_find(d.transactions, id, 'Transaction')));

  @override
  Future<Transaction> create({
    required String type,
    required String amount,
    required String accountId,
    required String categoryId,
    String? description,
    String? notes,
    required DateTime transactionDate,
    String? idempotencyKey,
  }) {
    if (type != 'income' && type != 'expense') {
      throw const ApiException('Transaction type must be income or expense.', statusCode: 422);
    }
    final paisa = _positiveAmount(amount);
    _checkDescription(description);

    return _store.write((d) {
      final account = _find(d.accounts, accountId, 'Account');
      if (account['is_archived'] == true) throw const ApiException('This account is archived.', statusCode: 400);
      _checkCategory(_find(d.categories, categoryId, 'Category'), type);
      _applyDelta(account, _signedDelta(type, paisa));
      final row = {
        'id': const Uuid().v4(),
        'type': type,
        'amount': formatPaisa(paisa),
        'account_id': accountId,
        'category_id': categoryId,
        'payment_method_id': null,
        'description': (description == null || description.trim().isEmpty) ? null : description.trim(),
        'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
        'transaction_date': _isoDate(transactionDate),
        'source': 'manual',
        'created_at': _now(),
      };
      d.transactions.add(row);
      return Transaction.fromJson(row);
    });
  }

  @override
  Future<Transaction> update(
    String id, {
    String? amount,
    String? accountId,
    String? categoryId,
    String? description,
    String? notes,
    DateTime? transactionDate,
  }) {
    final newPaisa = amount == null ? null : _positiveAmount(amount);
    _checkDescription(description);

    return _store.write((d) {
      final row = _find(d.transactions, id, 'Transaction');
      final type = row['type'] as String;
      final oldAccount = _find(d.accounts, row['account_id'] as String, 'Account');
      final newAccount = accountId == null ? oldAccount : _find(d.accounts, accountId, 'Account');
      if (!identical(newAccount, oldAccount) && newAccount['is_archived'] == true) {
        throw const ApiException('This account is archived.', statusCode: 400);
      }
      if (categoryId != null) _checkCategory(_find(d.categories, categoryId, 'Category'), type);

      final oldPaisa = parsePaisa(row['amount'] as String);
      final amountPaisa = newPaisa ?? oldPaisa;
      // Same account: apply only the net change (undoing first could dip
      // below zero even when the final balance is fine). Different account:
      // undo on the old one, apply on the new one. Any step failing aborts
      // the whole write.
      if (identical(newAccount, oldAccount)) {
        _applyDelta(oldAccount, _signedDelta(type, amountPaisa) - _signedDelta(type, oldPaisa));
      } else {
        _applyDelta(oldAccount, -_signedDelta(type, oldPaisa));
        _applyDelta(newAccount, _signedDelta(type, amountPaisa));
      }

      row['amount'] = formatPaisa(amountPaisa);
      row['account_id'] = newAccount['id'];
      if (categoryId != null) row['category_id'] = categoryId;
      if (description != null) row['description'] = description.trim().isEmpty ? null : description.trim();
      if (notes != null) row['notes'] = notes.trim().isEmpty ? null : notes.trim();
      if (transactionDate != null) row['transaction_date'] = _isoDate(transactionDate);
      return Transaction.fromJson(row);
    });
  }

  @override
  Future<void> delete(String id) => _store.write((d) {
        final row = _find(d.transactions, id, 'Transaction');
        final account = _find(d.accounts, row['account_id'] as String, 'Account');
        _applyDelta(account, -_signedDelta(row['type'] as String, parsePaisa(row['amount'] as String)));
        d.transactions.remove(row);
      });

  static int _positiveAmount(String amount) {
    final paisa = parsePaisa(amount);
    if (paisa <= 0) throw const ApiException('Amount must be greater than 0.', statusCode: 422);
    return paisa;
  }

  static void _checkDescription(String? description) {
    if (description != null && description.trim().length > 255) {
      throw const ApiException('Description can be at most 255 characters.', statusCode: 422);
    }
  }

  static void _checkCategory(Map<String, dynamic> category, String type) {
    if (category['is_archived'] == true) throw const ApiException('This category is archived.', statusCode: 400);
    if (category['kind'] != type) {
      throw ApiException('"${category['name']}" is not an $type category.', statusCode: 400);
    }
  }
}

class LocalDashboardApi implements DashboardApi {
  final GuestStore _store;
  final DateTime Function() _today;
  LocalDashboardApi(this._store, {DateTime Function()? today}) : _today = today ?? DateTime.now;

  @override
  Future<DashboardSummary> fetch() => _store.read((d) {
        final now = _today();
        final monthStart = _isoDate(DateTime(now.year, now.month, 1));
        final monthEnd = _isoDate(DateTime(now.year, now.month + 1, 0));

        final totalBalance = d.accounts
            .where((a) => a['is_archived'] != true)
            .fold<int>(0, (sum, a) => sum + parsePaisa(a['current_balance'] as String));

        var income = 0;
        var expense = 0;
        final byCategory = <String, int>{};
        for (final t in d.transactions) {
          final date = t['transaction_date'] as String;
          if (date.compareTo(monthStart) < 0 || date.compareTo(monthEnd) > 0) continue;
          final paisa = parsePaisa(t['amount'] as String);
          if (t['type'] == 'income') {
            income += paisa;
          } else {
            expense += paisa;
            final categoryId = t['category_id'] as String;
            byCategory[categoryId] = (byCategory[categoryId] ?? 0) + paisa;
          }
        }

        final categoryNames = {for (final c in d.categories) c['id'] as String: c['name'] as String};
        final breakdown = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final recent = [...d.transactions]..sort(_compareNewestFirst);

        return DashboardSummary(
          totalBalance: formatPaisa(totalBalance),
          monthlyIncome: formatPaisa(income),
          monthlyExpense: formatPaisa(expense),
          netSavings: formatPaisa(income - expense),
          moneyLentOutstanding: formatPaisa(0),
          moneyBorrowedOutstanding: formatPaisa(0),
          categoryBreakdown: [
            for (final e in breakdown)
              CategoryBreakdownItem(
                categoryId: e.key,
                categoryName: categoryNames[e.key] ?? '',
                total: formatPaisa(e.value),
              ),
          ],
          recentTransactions: recent.take(5).map(Transaction.fromJson).toList(),
        );
      });
}
