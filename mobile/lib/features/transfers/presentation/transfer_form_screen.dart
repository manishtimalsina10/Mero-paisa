import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calendar/bs_date_utils.dart';
import '../../../core/calendar/unified_date_picker.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../transactions/presentation/transactions_providers.dart';
import '../../../shared/widgets/empty_prerequisite_card.dart';
import 'transfers_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

class TransferFormScreen extends ConsumerStatefulWidget {
  const TransferFormScreen({super.key});

  @override
  ConsumerState<TransferFormScreen> createState() => _TransferFormScreenState();
}

class _TransferFormScreenState extends ConsumerState<TransferFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _fromAccountId;
  String? _toAccountId;
  DateTime _date = DateTime.now();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_fromAccountId == null || _toAccountId == null) {
      setState(() => _error = l10n.errorSelectBothAccounts);
      return;
    }
    if (_fromAccountId == _toAccountId) {
      setState(() => _error = l10n.errorAccountsMustDiffer);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(transfersApiProvider).create(
            fromAccountId: _fromAccountId!,
            toAccountId: _toAccountId!,
            amount: _amountController.text.trim(),
            description: _descriptionController.text.trim(),
            transferDate: _date,
          );
      ref.invalidate(accountsListProvider);
      ref.invalidate(dashboardProvider);
      ref.read(transactionsListProvider.notifier).refresh();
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
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).transferMoney);
    final l10n = AppLocalizations.of(context);
    final accountsAsync = ref.watch(accountsListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.transferMoney)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              accountsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(l10n.couldNotLoadAccounts(e.toString())),
                data: (accounts) {
                  if (accounts.length < 2) {
                    return EmptyPrerequisiteCard(
                      message: l10n.needTwoAccountsForTransfer,
                      actionLabel: l10n.addAccount,
                      onTap: () => context.push('/accounts'),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _fromAccountId,
                        decoration: InputDecoration(labelText: l10n.fromAccount),
                        items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                        onChanged: (value) => setState(() => _fromAccountId = value),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _toAccountId,
                        decoration: InputDecoration(labelText: l10n.toAccount),
                        items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                        onChanged: (value) => setState(() => _toAccountId = value),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: l10n.amountNpr, prefixText: 'रु. '),
                validator: (v) {
                  final parsed = double.tryParse(v ?? '');
                  if (parsed == null || parsed <= 0) return l10n.errorEnterValidAmount;
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.date),
                subtitle: Text(
                  formatDateForDisplay(
                    _date,
                    useBsCalendar: ref.watch(authControllerProvider).user?.preferredCalendar == 'BS',
                    isNepali: Localizations.localeOf(context).languageCode == 'ne',
                  ),
                ),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final picked = await pickDate(
                    context,
                    ref,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(labelText: l10n.descriptionOptional),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.transfer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
