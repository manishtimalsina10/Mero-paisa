import 'package:flutter/material.dart';

import '../../../core/utils/currency_formatter.dart';

class HorizontalBarItem {
  final String label;
  final double value;
  final Color color;

  const HorizontalBarItem({required this.label, required this.value, required this.color});
}

/// Magnitude comparison across named entities (categories, accounts) as
/// horizontal bars with a direct text label and value on every row, so
/// identity is never carried by color alone.
class HorizontalBarList extends StatelessWidget {
  final List<HorizontalBarItem> items;

  const HorizontalBarList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final maxValue = items.map((i) => i.value).fold<double>(0, (a, b) => a > b ? a : b);

    return Column(
      children: items.map((item) {
        final fraction = maxValue > 0 ? (item.value / maxValue).clamp(0, 1).toDouble() : 0.0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(item.label, style: Theme.of(context).textTheme.bodyMedium, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  Text(formatCurrency(item.value.toStringAsFixed(2)), style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 8,
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  color: item.color,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
