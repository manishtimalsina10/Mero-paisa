import 'package:dio/dio.dart';

import '../../transactions/domain/transaction.dart';
import '../domain/account.dart';

class AccountsApi {
  final Dio _dio;
  AccountsApi(this._dio);

  Future<List<Account>> list({bool includeArchived = false}) async {
    final response = await _dio.get('/accounts', queryParameters: {'include_archived': includeArchived});
    return (response.data as List).map((e) => Account.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Account> get(String id) async {
    final response = await _dio.get('/accounts/$id');
    return Account.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Account> create({
    required String name,
    required String accountType,
    required String openingBalance,
  }) async {
    final response = await _dio.post(
      '/accounts',
      data: {'name': name, 'account_type': accountType, 'opening_balance': openingBalance},
    );
    return Account.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Account> update(String id, {String? name}) async {
    final response = await _dio.patch('/accounts/$id', data: {if (name != null) 'name': name});
    return Account.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> archive(String id) async {
    await _dio.post('/accounts/$id/archive');
  }

  Future<TransactionPage> transactions(String id, {int page = 1}) async {
    final response = await _dio.get('/accounts/$id/transactions', queryParameters: {'page': page});
    return TransactionPage.fromJson(response.data as Map<String, dynamic>);
  }
}
