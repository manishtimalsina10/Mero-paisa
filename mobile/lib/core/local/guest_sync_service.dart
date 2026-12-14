import '../../features/accounts/data/accounts_api.dart';
import '../../features/auth/data/auth_api.dart';
import '../../features/categories/data/categories_api.dart';
import '../../features/transactions/data/transactions_api.dart';
import 'guest_store.dart';

/// Uploads everything a guest created offline to the account they just
/// signed in to ("Sign in to sync").
///
/// Safe to re-run after a failure: every uploaded record's server id is
/// saved to [GuestData.syncMap] immediately, so a retry skips what already
/// made it, and transactions are sent with their local id as the
/// Idempotency-Key, so even a request whose response was lost is not
/// duplicated.
class GuestSyncService {
  final GuestStore store;
  final AccountsApi accounts;
  final CategoriesApi categories;
  final TransactionsApi transactions;
  final AuthApi auth;

  GuestSyncService({
    required this.store,
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.auth,
  });

  Future<void> upload() async {
    final data = await store.read((d) => d);
    final synced = Map<String, String>.from(data.syncMap);

    Future<void> record(String localKey, String serverId) async {
      synced[localKey] = serverId;
      await store.recordSynced(localKey, serverId);
    }

    // 1. Categories: defaults map onto the server's matching system
    //    categories; custom ones reuse a same-named server category or are created.
    final usedCategoryIds = {for (final t in data.transactions) t['category_id'] as String};
    final serverCategories = await categories.list(includeArchived: true);
    for (final c in data.categories) {
      final localId = c['id'] as String;
      if (synced.containsKey(localId)) continue;
      final name = (c['name'] as String).toLowerCase();
      final kind = c['kind'] as String;
      final isSystem = c['is_system'] == true;
      final candidates = serverCategories.where(
        (s) => s.kind == kind && s.name.toLowerCase() == name && !s.isArchived && (!isSystem || s.isSystem),
      );
      if (candidates.isNotEmpty) {
        await record(localId, candidates.first.id);
      } else if (c['is_archived'] == true && !usedCategoryIds.contains(localId)) {
        continue; // Archived and never used: nothing worth carrying over.
      } else {
        final created = await categories.create(name: c['name'] as String, kind: kind);
        await record(localId, created.id);
      }
    }

    // 2. Accounts, with their opening balance.
    for (final a in data.accounts) {
      final localId = a['id'] as String;
      if (synced.containsKey(localId)) continue;
      final created = await accounts.create(
        name: a['name'] as String,
        accountType: a['account_type'] as String,
        openingBalance: a['opening_balance'] as String,
      );
      await record(localId, created.id);
    }

    // 3. Transactions: all income first, then expenses (each in the order
    //    they were entered). The server rejects any step that would take a
    //    balance below zero; since the final local balances are all >= 0,
    //    adding every credit before any debit guarantees no intermediate
    //    step can go negative, whatever order edits happened in locally.
    int byCreated(Map<String, dynamic> a, Map<String, dynamic> b) =>
        (a['created_at'] as String).compareTo(b['created_at'] as String);
    final ordered = [
      ...data.transactions.where((t) => t['type'] == 'income').toList()..sort(byCreated),
      ...data.transactions.where((t) => t['type'] != 'income').toList()..sort(byCreated),
    ];
    for (final t in ordered) {
      final localId = t['id'] as String;
      if (synced.containsKey(localId)) continue;
      final created = await transactions.create(
        type: t['type'] as String,
        amount: t['amount'] as String,
        accountId: synced[t['account_id'] as String]!,
        categoryId: synced[t['category_id'] as String]!,
        description: t['description'] as String?,
        notes: t['notes'] as String?,
        transactionDate: DateTime.parse(t['transaction_date'] as String),
        idempotencyKey: localId,
      );
      await record(localId, created.id);
    }

    // 4. Archive what the guest had archived, now that its history is uploaded.
    for (final a in data.accounts.where((a) => a['is_archived'] == true)) {
      final key = 'archived:${a['id']}';
      if (synced.containsKey(key)) continue;
      await accounts.archive(synced[a['id'] as String]!);
      await record(key, 'done');
    }
    for (final c in data.categories.where((c) => c['is_archived'] == true && c['is_system'] != true)) {
      final serverId = synced[c['id'] as String];
      final key = 'archived:${c['id']}';
      if (serverId == null || synced.containsKey(key)) continue;
      await categories.archive(serverId);
      await record(key, 'done');
    }

    // 5. Carry over display preferences the guest actually changed (leaving
    //    defaults alone, so signing in to an existing account doesn't reset
    //    its own choices back to the defaults).
    final user = data.guestUser;
    if (user != null) {
      String? changed(String key, String defaultValue) {
        final value = user[key] as String?;
        return value == null || value == defaultValue ? null : value;
      }

      final theme = changed('theme', 'system');
      final language = changed('preferred_language', 'en');
      final calendar = changed('preferred_calendar', 'AD');
      if (theme != null || language != null || calendar != null) {
        await auth.updatePreferences(theme: theme, preferredLanguage: language, preferredCalendar: calendar);
      }
    }
  }
}
