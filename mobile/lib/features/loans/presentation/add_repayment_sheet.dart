import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/empty_prerequisite_card.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../domain/loan.dart';
import 'loans_providers.dart';

Future<void> showAddRepaymentSheet(BuildContext context, Loan loan) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => _AddRepaymentSheet(loan: loan),
  );
}

class _AddRepaymentSheet extends ConsumerStatefulWidget {
  final Loan loan;
  const _AddRepaymentSheet({required this.loan});

  @override
  ConsumerState<_AddRepaymentSheet> createState() => _AddRepaymentSheetState();
}

class _AddRepaymentSheetState extends ConsumerState<_AddRepaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  String? _accountId;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountId = widget.loan.accountId;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _accountId == null) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(loansApiProvider).addRepayment(
            widget.loan.id,
            amount: _amountController.text.trim(),
            repaymentDate: DateTime.now(),
            accountId: _accountId!,
          );
      ref.invalidate(loanProvider(widget.loan.id));
      ref.invalidate(loanRepaymentsProvider(widget.loan.id));
      ref.invalidate(loansListProvider);
      ref.invalidate(accountsListProvider);
      ref.invalidate(dashboardProvider);
      if (mounted) Navigator.of(context).pop();
    } on DioException catch (e) {
      setState(() => _error = ApiException.fromDioException(e).toString());
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accountsAsync = ref.watch(accountsListProvider);
    final isLent = widget.loan.direction == 'lent';

    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.recordRepayment, style: Theme.of(context).textTheme.titleLarge),
            Text(
              l10n.remainingBalanceAmount('रु. ${widget.loan.remainingBalance}'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.amountNpr, prefixText: 'रु. '),
              validator: (v) {
                final parsed = double.tryParse(v ?? '');
                final remaining = double.tryParse(widget.loan.remainingBalance) ?? 0;
                if (parsed == null || parsed <= 0) return l10n.errorEnterValidAmount;
                if (parsed > remaining) return l10n.errorExceedsRemainingBalance;
                return null;
              },
            ),
            const SizedBox(height: 12),
            accountsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(l10n.couldNotLoadAccounts(e.toString())),
              data: (accounts) {
                if (accounts.isEmpty) {
                  return EmptyPrerequisiteCard(
                    message: l10n.noAccountsYet,
                    actionLabel: l10n.addAccount,
                    onTap: () => context.push('/accounts'),
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: accounts.any((a) => a.id == _accountId) ? _accountId : null,
                  decoration: InputDecoration(labelText: isLent ? l10n.receiveIntoAccount : l10n.payFromAccount),
                  items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                  onChanged: (value) => setState(() => _accountId = value),
                );
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.saveRepayment),
            ),
          ],
        ),
      ),
    );
  }
}
