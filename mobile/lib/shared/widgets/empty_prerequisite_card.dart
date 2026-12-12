import 'package:flutter/material.dart';

/// Shown in place of a form dropdown when its source list (accounts,
/// categories, ...) is empty, instead of rendering a `DropdownButtonFormField`
/// with no items -- Flutter auto-disables such a dropdown with no visible
/// explanation, which otherwise looks like a broken/unresponsive control.
class EmptyPrerequisiteCard extends StatelessWidget {
  final String message;
  final String actionLabel;
  final VoidCallback onTap;

  const EmptyPrerequisiteCard({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: TextStyle(color: colorScheme.onErrorContainer)),
            const SizedBox(height: 12),
            FilledButton(onPressed: onTap, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
