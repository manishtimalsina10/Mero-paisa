import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/accounts/presentation/account_detail_screen.dart';
import '../../features/accounts/presentation/accounts_screen.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/auth_state.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/budgets/presentation/budget_form_screen.dart';
import '../../features/budgets/presentation/budgets_screen.dart';
import '../../features/categories/presentation/categories_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/detected_signals/presentation/review_queue_screen.dart';
import '../../features/loans/presentation/loan_detail_screen.dart';
import '../../features/loans/presentation/loan_form_screen.dart';
import '../../features/loans/presentation/loans_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/transactions/presentation/transaction_form_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/transfers/presentation/transfer_form_screen.dart';
import '../../features/voice/presentation/voice_entry_screen.dart';
import '../../shared/widgets/main_shell.dart';
import 'splash_screen.dart';

final goRouterProvider = Provider<GoRouter>((ref) {
  final authStatus = ref.watch(authControllerProvider.select((s) => s.status));

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final isAuthRoute = loc == '/login' || loc == '/register';

      if (authStatus == AuthStatus.unknown || authStatus == AuthStatus.bootstrapFailed) {
        // bootstrapFailed means we couldn't confirm the stored session over
        // the network -- not that it's invalid -- so stay on the splash
        // screen (which offers a retry) rather than bouncing to login.
        return loc == '/splash' ? null : '/splash';
      }
      if (authStatus == AuthStatus.unauthenticated) {
        return isAuthRoute ? null : '/login';
      }
      if (authStatus == AuthStatus.guest) {
        // A local guest session is trusted as-is (no remote token check) and
        // goes straight to the app. Login/register stay reachable so the
        // guest can "Sign in to sync".
        return loc == '/splash' ? '/' : null;
      }
      // authenticated
      if (isAuthRoute || loc == '/splash') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (context, state) => const DashboardScreen())]),
          StatefulShellBranch(
            routes: [GoRoute(path: '/transactions', builder: (context, state) => const TransactionsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/budgets', builder: (context, state) => const BudgetsScreen())],
          ),
          StatefulShellBranch(routes: [GoRoute(path: '/loans', builder: (context, state) => const LoansScreen())]),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen())],
          ),
        ],
      ),
      GoRoute(path: '/accounts', builder: (context, state) => const AccountsScreen()),
      GoRoute(
        path: '/accounts/:id',
        builder: (context, state) => AccountDetailScreen(accountId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/transactions/new',
        builder: (context, state) => TransactionFormScreen(initialType: state.uri.queryParameters['type']),
      ),
      GoRoute(
        path: '/transactions/:id/edit',
        builder: (context, state) => TransactionFormScreen(transactionId: state.pathParameters['id']),
      ),
      GoRoute(path: '/transfers/new', builder: (context, state) => const TransferFormScreen()),
      GoRoute(path: '/voice/new', builder: (context, state) => const VoiceEntryScreen()),
      GoRoute(path: '/budgets/new', builder: (context, state) => const BudgetFormScreen()),
      GoRoute(path: '/loans/new', builder: (context, state) => const LoanFormScreen()),
      GoRoute(
        path: '/loans/:id',
        builder: (context, state) => LoanDetailScreen(loanId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/categories', builder: (context, state) => const CategoriesScreen()),
      GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
      GoRoute(path: '/reports', builder: (context, state) => const ReportsScreen()),
      GoRoute(path: '/detected-signals', builder: (context, state) => const ReviewQueueScreen()),
    ],
  );
});
