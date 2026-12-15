import 'package:dio/dio.dart';

import '../../models/model_json.dart';
import '../../models/models.dart';
import 'remote_errors.dart';

/// The server's records, as app models. Every id going in or coming out of
/// this interface is a **server** id; the sync engine translates them.
///
/// Every failure is a `RepositoryException` (`network` for anything that
/// may succeed on retry), or `SessionUnauthorized`.
abstract class SyncRemote {
  /// Includes archived accounts. `balancePaisa` is the server's balance.
  Future<List<Account>> listAccounts();
  Future<Account> createAccount(Account account);
  Future<Account> updateAccount(String id, {required String name, required AccountType type});
  Future<Account> archiveAccount(String id);

  /// The user's categories plus the shared built-ins (`isSystem`), archived
  /// included.
  Future<List<Category>> listCategories();
  Future<Category> createCategory(Category category);
  Future<Category> updateCategory(String id, {required String name});
  Future<Category> archiveCategory(String id);

  /// Every expense and income (all pages).
  Future<List<TxnRecord>> listTransactions();

  /// Repeating a call with the same [idempotencyKey] returns the first
  /// result instead of adding a second transaction.
  Future<TxnRecord> createTransaction(TxnRecord txn, {required String idempotencyKey});
  Future<TxnRecord> updateTransaction(String id, TxnRecord txn);

  /// Already gone counts as done.
  Future<void> deleteTransaction(String id);

  /// Every transfer (all pages), as `TxnType.transfer` records.
  Future<List<TxnRecord>> listTransfers();
  Future<TxnRecord> createTransfer(TxnRecord transfer, {required String idempotencyKey});
}

/// [SyncRemote] over the app's authenticated Dio client.
class ApiSyncRemote implements SyncRemote {
  ApiSyncRemote(this._dio, {DateTime Function()? clock, this.pageSize = 100}) : _clock = clock ?? DateTime.now;

  final Dio _dio;
  final DateTime Function() _clock;
  final int pageSize;

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } catch (e) {
      throw remoteError(e);
    }
  }

  Map<String, dynamic> _map(Response<dynamic> r) => (r.data as Map).cast<String, dynamic>();
  List<Map<String, dynamic>> _list(Object? data) =>
      (data as List).map((e) => (e as Map).cast<String, dynamic>()).toList();

  // ---- accounts ----

  @override
  Future<List<Account>> listAccounts() => _call(() async {
        final r = await _dio.get('/accounts', queryParameters: {'include_archived': true});
        return _list(r.data).map(_account).toList();
      });

  @override
  Future<Account> createAccount(Account a) => _call(() async {
        final r = await _dio.post('/accounts', data: {
          'name': a.name,
          'account_type': a.type.name,
          'opening_balance': paisaToDecimal(a.openingBalancePaisa),
          'currency': a.currency,
        });
        return _account(_map(r));
      });

  @override
  Future<Account> updateAccount(String id, {required String name, required AccountType type}) => _call(() async {
        final r = await _dio.patch('/accounts/$id', data: {'name': name, 'account_type': type.name});
        return _account(_map(r));
      });

  @override
  Future<Account> archiveAccount(String id) => _call(() async => _account(_map(await _dio.post('/accounts/$id/archive'))));

  // ---- categories ----

  @override
  Future<List<Category>> listCategories() => _call(() async {
        final r = await _dio.get('/categories', queryParameters: {'include_archived': true});
        return _list(r.data).map(_category).toList();
      });

  @override
  Future<Category> createCategory(Category c) => _call(() async {
        final r = await _dio.post('/categories', data: {'name': c.name, 'kind': c.kind.name});
        return _category(_map(r));
      });

  @override
  Future<Category> updateCategory(String id, {required String name}) => _call(() async {
        final r = await _dio.patch('/categories/$id', data: {'name': name});
        return _category(_map(r));
      });

  @override
  Future<Category> archiveCategory(String id) =>
      _call(() async => _category(_map(await _dio.post('/categories/$id/archive'))));

  // ---- transactions ----

  @override
  Future<List<TxnRecord>> listTransactions() => _call(() async {
        final out = <TxnRecord>[];
        for (var page = 1;; page++) {
          final r = await _dio.get('/transactions', queryParameters: {'page': page, 'page_size': pageSize});
          final body = _map(r);
          final items = _list(body['items']);
          out.addAll(items.map(_transaction));
          if (items.length < pageSize || out.length >= (body['total'] as num).toInt()) return out;
        }
      });

  @override
  Future<TxnRecord> createTransaction(TxnRecord t, {required String idempotencyKey}) => _call(() async {
        final r = await _dio.post(
          '/transactions',
          data: {
            'type': t.type.name,
            'amount': paisaToDecimal(t.amountPaisa),
            'account_id': t.accountId,
            'category_id': t.categoryId,
            'description': t.description,
            'notes': t.notes,
            'transaction_date': toIsoDate(t.date),
            'source': t.source.name,
          },
          options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        );
        return _transaction(_map(r));
      });

  @override
  Future<TxnRecord> updateTransaction(String id, TxnRecord t) => _call(() async {
        final r = await _dio.patch('/transactions/$id', data: {
          'amount': paisaToDecimal(t.amountPaisa),
          'account_id': t.accountId,
          'category_id': t.categoryId,
          'description': t.description,
          'notes': t.notes,
          'transaction_date': toIsoDate(t.date),
        });
        return _transaction(_map(r));
      });

  @override
  Future<void> deleteTransaction(String id) async {
    try {
      await _dio.delete('/transactions/$id');
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return;
      throw remoteError(e);
    } catch (e) {
      throw remoteError(e);
    }
  }

  // ---- transfers ----

  @override
  Future<List<TxnRecord>> listTransfers() => _call(() async {
        final out = <TxnRecord>[];
        for (var page = 1;; page++) {
          final r = await _dio.get('/transfers', queryParameters: {'page': page, 'page_size': pageSize});
          final items = _list(r.data);
          out.addAll(items.map(_transfer));
          if (items.length < pageSize) return out;
        }
      });

  @override
  Future<TxnRecord> createTransfer(TxnRecord t, {required String idempotencyKey}) => _call(() async {
        final r = await _dio.post(
          '/transfers',
          data: {
            'from_account_id': t.accountId,
            'to_account_id': t.toAccountId,
            'amount': paisaToDecimal(t.amountPaisa),
            'description': t.description,
            'transfer_date': toIsoDate(t.date),
          },
          options: Options(headers: {'Idempotency-Key': idempotencyKey}),
        );
        return _transfer(_map(r));
      });

  // ---- JSON -> models (server ids; timestamps are "now", the API has none) ----

  DateTime _now() => _clock().toUtc();

  Account _account(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: AccountType.values.firstWhere((t) => t.name == j['account_type'], orElse: () => AccountType.other),
        currency: (j['currency'] as String?) ?? 'NPR',
        openingBalancePaisa: decimalToPaisa(j['opening_balance']),
        balancePaisa: decimalToPaisa(j['current_balance']),
        isArchived: j['is_archived'] as bool? ?? false,
        createdAt: _now(),
        updatedAt: _now(),
        syncStatus: SyncStatus.synced,
      );

  Category _category(Map<String, dynamic> j) => Category(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: j['kind'] == 'income' ? CategoryKind.income : CategoryKind.expense,
        isSystem: j['is_system'] as bool? ?? false,
        isArchived: j['is_archived'] as bool? ?? false,
        createdAt: _now(),
        updatedAt: _now(),
        syncStatus: SyncStatus.synced,
      );

  TxnRecord _transaction(Map<String, dynamic> j) => TxnRecord(
        id: j['id'] as String,
        type: j['type'] == 'income' ? TxnType.income : TxnType.expense,
        amountPaisa: decimalToPaisa(j['amount']),
        accountId: j['account_id'] as String,
        categoryId: j['category_id'] as String,
        description: j['description'] as String?,
        notes: j['notes'] as String?,
        date: parseIsoDate(j['transaction_date']),
        source: TxnSource.values.firstWhere((s) => s.name == j['source'], orElse: () => TxnSource.manual),
        createdAt: _now(),
        updatedAt: _now(),
        syncStatus: SyncStatus.synced,
      );

  TxnRecord _transfer(Map<String, dynamic> j) => TxnRecord(
        id: j['id'] as String,
        type: TxnType.transfer,
        amountPaisa: decimalToPaisa(j['amount']),
        accountId: j['from_account_id'] as String,
        toAccountId: j['to_account_id'] as String,
        description: j['description'] as String?,
        date: parseIsoDate(j['transfer_date']),
        createdAt: _now(),
        updatedAt: _now(),
        syncStatus: SyncStatus.synced,
      );
}

/// 12345 paisa -> "123.45" (sent as a string so no float rounding happens).
String paisaToDecimal(int paisa) {
  final sign = paisa < 0 ? '-' : '';
  final abs = paisa.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// The server's Decimal (a string like "123.45", or a number) -> paisa.
int decimalToPaisa(Object? value) {
  final text = value is num ? value.toStringAsFixed(2) : (value as String).trim();
  final negative = text.startsWith('-');
  final digits = negative ? text.substring(1) : text;
  final parts = digits.split('.');
  final rupees = int.parse(parts[0].isEmpty ? '0' : parts[0]);
  final fraction = parts.length > 1 ? '${parts[1]}00'.substring(0, 2) : '00';
  final paisa = rupees * 100 + int.parse(fraction);
  return negative ? -paisa : paisa;
}
