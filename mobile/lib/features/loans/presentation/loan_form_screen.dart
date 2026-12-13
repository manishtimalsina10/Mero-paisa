import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calendar/bs_date_utils.dart';
import '../../../core/calendar/unified_date_picker.dart';
import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/empty_prerequisite_card.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'loans_providers.dart';

class LoanFormScreen extends ConsumerStatefulWidget {
  const LoanFormScreen({super.key});

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends ConsumerState<LoanFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _direction = 'lent';
  String? _accountId;
  DateTime _loanDate = DateTime.now();
  DateTime? _dueDate;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_accountId == null) {
      setState(() => _error = l10n.errorSelectAnAccount);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(loansApiProvider).create(
            direction: _direction,
            counterpartyName: _nameController.text.trim(),
            principalAmount: _amountController.text.trim(),
            loanDate: _loanDate,
            dueDate: _dueDate,
            description: _descriptionController.text.trim(),
            accountId: _accountId!,
          );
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
    final useBsCalendar = ref.watch(authControllerProvider).user?.preferredCalendar == 'BS';
    final isNepali = Localizations.localeOf(context).languageCode == 'ne';
    String fmt(DateTime d) => formatDateForDisplay(d, useBsCalendar: useBsCalendar, isNepali: isNepali);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.addLoan)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'lent', label: Text(l10n.iLentMoney)),
                  ButtonSegment(value: 'borrowed', label: Text(l10n.iBorrowedMoney)),
                ],
                selected: {_direction},
                onSelectionChanged: (s) => setState(() => _direction = s.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.otherPersonsName),
                validator: (v) => (v == null || v.trim().isEmpty) ? l10n.errorEnterAName : null,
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
                    initialValue: _accountId,
                    decoration: InputDecoration(
                      labelText: _direction == 'lent' ? l10n.payFromAccount : l10n.receiveIntoAccount,
                    ),
                    items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                    onChanged: (value) => setState(() => _accountId = value),
                  );
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.loanDate),
                subtitle: Text(fmt(_loanDate)),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final picked = await pickDate(
                    context,
                    ref,
                    initialDate: _loanDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (picked != null) setState(() => _loanDate = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.dueDateOptional),
                subtitle: Text(_dueDate == null ? l10n.none : fmt(_dueDate!)),
                trailing: const Icon(Icons.event_outlined),
                onTap: () async {
                  final picked = await pickDate(
                    context,
                    ref,
                    initialDate: _dueDate ?? _loanDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _dueDate = picked);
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
                    : Text(l10n.saveLoan),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
