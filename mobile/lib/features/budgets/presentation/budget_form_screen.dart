import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/empty_prerequisite_card.dart';
import '../../categories/presentation/categories_providers.dart';
import 'budgets_providers.dart';

class BudgetFormScreen extends ConsumerStatefulWidget {
  const BudgetFormScreen({super.key});

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  String _scope = 'overall';
  String? _categoryId;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_scope == 'category' && _categoryId == null) {
      setState(() => _error = l10n.errorSelectACategory);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    final (year, month) = ref.read(currentPeriodProvider);
    try {
      await ref.read(budgetsApiProvider).create(
            scope: _scope,
            categoryId: _scope == 'category' ? _categoryId : null,
            periodMonth: month,
            periodYear: year,
            amountLimit: _amountController.text.trim(),
          );
      ref.invalidate(budgetsSummaryProvider);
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
    final categoriesAsync = ref.watch(categoriesByKindProvider('expense'));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.newBudget)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'overall', label: Text(l10n.overallBudget)),
                  ButtonSegment(value: 'category', label: Text(l10n.byCategory)),
                ],
                selected: {_scope},
                onSelectionChanged: (s) => setState(() => _scope = s.first),
              ),
              if (_scope == 'category') ...[
                const SizedBox(height: 12),
                categoriesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text(l10n.couldNotLoadCategories(e.toString())),
                  data: (categories) {
                    if (categories.isEmpty) {
                      return EmptyPrerequisiteCard(
                        message: l10n.noCategoriesYet,
                        actionLabel: l10n.newCategory,
                        onTap: () => context.push('/categories'),
                      );
                    }
                    return DropdownButtonFormField<String>(
                      initialValue: _categoryId,
                      decoration: InputDecoration(labelText: l10n.category),
                      items: categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                      onChanged: (value) => setState(() => _categoryId = value),
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: l10n.monthlyLimitNpr, prefixText: 'रु. '),
                validator: (v) {
                  final parsed = double.tryParse(v ?? '');
                  if (parsed == null || parsed <= 0) return l10n.errorEnterValidAmount;
                  return null;
                },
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
                    : Text(l10n.createBudget),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
