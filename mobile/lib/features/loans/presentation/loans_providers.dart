import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/loans_api.dart';
import '../domain/loan.dart';

final loansApiProvider = Provider<LoansApi>((ref) => LoansApi(ref.read(dioProvider)));

final loansListProvider = FutureProvider.autoDispose<List<Loan>>((ref) {
  return ref.read(loansApiProvider).list();
});

final loanProvider = FutureProvider.autoDispose.family<Loan, String>((ref, id) {
  return ref.read(loansApiProvider).get(id);
});

final loanRepaymentsProvider = FutureProvider.autoDispose.family<List<LoanRepayment>, String>((ref, loanId) {
  return ref.read(loansApiProvider).repayments(loanId);
});
