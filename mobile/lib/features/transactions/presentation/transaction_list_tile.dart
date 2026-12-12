import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/bs_date_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../categories/presentation/categories_providers.dart';
import '../domain/transaction.dart';

/// Shows a transaction's category name by looking it up from the cached
/// category list rather than a dedicated per-row network call.
class TransactionListTile extends ConsumerWidget {
  final Transaction transaction;
  final VoidCallback? onTap;

  const TransactionListTile({super.key, required this.transaction, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(allCategoriesProvider).valueOrNull ?? const [];
    final matchingCategory = categories.where((c) => c.id == transaction.categoryId);
    final categoryName = matchingCategory.isNotEmpty ? matchingCategory.first.name : '';

    final isIncome = transaction.type == 'income';
    final semantic = AppSemanticColors.of(Theme.of(context).brightness);
    final color = isIncome ? semantic.income : semantic.expense;
    final dateLabel = formatDateForDisplay(
      DateTime.parse(transaction.transactionDate),
      useBsCalendar: ref.watch(authControllerProvider).user?.preferredCalendar == 'BS',
      isNepali: Localizations.localeOf(context).languageCode == 'ne',
    );

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: color, size: 20),
      ),
      title: Text(transaction.description?.isNotEmpty == true ? transaction.description! : categoryName),
      subtitle: Text('$categoryName · $dateLabel'),
      trailing: Text(
        '${isIncome ? '+' : '-'}${formatCurrency(transaction.amount, showSymbol: false)}',
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15),
      ),
    );
  }
}
