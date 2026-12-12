import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../categories/presentation/categories_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'transactions_providers.dart';

/// Add/edit screen for a single income or expense transaction.
/// `initialType` seeds a new transaction's type (from the dashboard's quick
/// actions); `transactionId` switches the screen into edit mode.
class TransactionFormScreen extends ConsumerStatefulWidget {
  final String? initialType;
  final String? transactionId;

  const TransactionFormScreen({super.key, this.initialType, this.transactionId});

  @override
  ConsumerState<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();

  String _type = 'expense';
  String? _accountId;
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _isSubmitting = false;
  bool _isLoadingExisting = false;
  String? _error;

  bool get _isEditing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'income' ? 'income' : 'expense';
    if (_isEditing) _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() => _isLoadingExisting = true);
    try {
      final txn = await ref.read(transactionsApiProvider).get(widget.transactionId!);
      _type = txn.type;
      _accountId = txn.accountId;
      _categoryId = txn.categoryId;
      _amountController.text = txn.amount;
      _descriptionController.text = txn.description ?? '';
      _notesController.text = txn.notes ?? '';
      _date = DateTime.parse(txn.transactionDate);
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _isLoadingExisting = false);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate() || _accountId == null || _categoryId == null) {
      setState(
        () => _error = _accountId == null || _categoryId == null ? l10n.errorSelectAccountAndCategory : null,
      );
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      if (_isEditing) {
        await ref.read(transactionsApiProvider).update(
              widget.transactionId!,
              amount: _amountController.text.trim(),
              accountId: _accountId,
              categoryId: _categoryId,
              description: _descriptionController.text.trim(),
              notes: _notesController.text.trim(),
              transactionDate: _date,
            );
      } else {
        await ref.read(transactionsApiProvider).create(
              type: _type,
              amount: _amountController.text.trim(),
              accountId: _accountId!,
              categoryId: _categoryId!,
              description: _descriptionController.text.trim(),
              notes: _notesController.text.trim(),
              transactionDate: _date,
            );
      }
      ref.invalidate(accountsListProvider);
      ref.invalidate(dashboardProvider);
      ref.read(transactionsListProvider.notifier).refresh();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTransactionTitle),
        content: Text(l10n.deleteTransactionBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.delete)),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(transactionsApiProvider).delete(widget.transactionId!);
    ref.invalidate(accountsListProvider);
    ref.invalidate(dashboardProvider);
    ref.read(transactionsListProvider.notifier).refresh();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accountsAsync = ref.watch(accountsListProvider);
    final categoriesAsync = ref.watch(categoriesByKindProvider(_type));

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? l10n.editTransaction : (_type == 'income' ? l10n.addIncome : l10n.addExpense)),
        actions: _isEditing ? [IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete)] : null,
      ),
      body: _isLoadingExisting
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_isEditing)
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(value: 'expense', label: Text(l10n.expense)),
                          ButtonSegment(value: 'income', label: Text(l10n.income)),
                        ],
                        selected: {_type},
                        onSelectionChanged: (selection) => setState(() {
                          _type = selection.first;
                          _categoryId = null;
                        }),
                      ),
                    const SizedBox(height: 16),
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
                      data: (accounts) => DropdownButtonFormField<String>(
                        initialValue: _accountId,
                        decoration: InputDecoration(labelText: l10n.account),
                        items: accounts
                            .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                            .toList(),
                        onChanged: (value) => setState(() => _accountId = value),
                      ),
                    ),
                    const SizedBox(height: 12),
                    categoriesAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => Text(l10n.couldNotLoadCategories(e.toString())),
                      data: (categories) => DropdownButtonFormField<String>(
                        initialValue: categories.any((c) => c.id == _categoryId) ? _categoryId : null,
                        decoration: InputDecoration(labelText: l10n.category),
                        items: categories
                            .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                            .toList(),
                        onChanged: (value) => setState(() => _categoryId = value),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.date),
                      subtitle: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
                      trailing: const Icon(Icons.calendar_today_outlined),
                      onTap: _pickDate,
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(labelText: l10n.descriptionOptional),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesController,
                      decoration: InputDecoration(labelText: l10n.notesOptional),
                      maxLines: 2,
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
                          : Text(_isEditing ? l10n.saveChanges : l10n.save),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
