import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/async_state_views.dart';
import 'categories_providers.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _addCategory(String kind) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.newCategory),
        content: TextField(controller: controller, decoration: InputDecoration(labelText: l10n.nameLabel)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: Text(l10n.add)),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await ref.read(categoriesApiProvider).create(name: name, kind: kind);
    ref.invalidate(categoriesByKindProvider('income'));
    ref.invalidate(categoriesByKindProvider('expense'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.categoriesTitle),
        bottom: TabBar(controller: _tabController, tabs: [Tab(text: l10n.tabExpense), Tab(text: l10n.tabIncome)]),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_CategoryList(kind: 'expense', onAdd: () => _addCategory('expense')), _CategoryList(kind: 'income', onAdd: () => _addCategory('income'))],
      ),
    );
  }
}

class _CategoryList extends ConsumerWidget {
  final String kind;
  final VoidCallback onAdd;

  const _CategoryList({required this.kind, required this.onAdd});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesByKindProvider(kind));

    return Scaffold(
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'categories_fab_$kind',
        onPressed: onAdd,
        child: const Icon(Icons.add),
      ),
      body: categoriesAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (categories) => ListView.builder(
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            return ListTile(
              leading: Icon(category.isSystem ? Icons.label_outline : Icons.label, color: category.isArchived ? Theme.of(context).disabledColor : null),
              title: Text(category.name, style: category.isArchived ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
              trailing: category.isSystem || category.isArchived
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.archive_outlined),
                      onPressed: () async {
                        await ref.read(categoriesApiProvider).archive(category.id);
                        ref.invalidate(categoriesByKindProvider(kind));
                      },
                    ),
            );
          },
        ),
      ),
    );
  }
}
