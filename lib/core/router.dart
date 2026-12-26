import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase.dart';
import '../features/assistant/chat_screen.dart';
import '../features/accounts/accounts_screen.dart';
import '../features/account/account_screen.dart';
import '../features/account/delete_account_screen.dart';
import '../features/account/legal_content.dart';
import '../features/account/legal_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/bills/bills_screen.dart';
import '../features/budgets/budgets_screen.dart';
import '../features/export/export_screen.dart';
import '../features/goals/goal_detail_screen.dart';
import '../features/goals/goals_screen.dart';
import '../features/split/friend_detail_screen.dart';
import '../features/split/split_form_screen.dart';
import '../features/split/split_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/transactions/txn_draft.dart';
import '../features/transactions/txn_form_screen.dart';
import '../features/transactions/txn_models.dart';

/// Lets GoRouter re-check redirects whenever login state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final client = ref.watch(supabaseProvider);
  final refresh = _AuthRefresh(client.auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = client.auth.currentSession != null;
      final onLogin = state.matchedLocation == '/login';

      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && onLogin) return '/';
      return null; // no redirect
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const AppShell()),
      GoRoute(path: '/login', builder: (context, state) => const AuthScreen()),
      GoRoute(
        path: '/accounts',
        builder: (context, state) => const AccountsScreen(),
      ),
      GoRoute(
        path: '/account',
        builder: (context, state) => const AccountScreen(),
      ),
      GoRoute(
        path: '/account/delete',
        builder: (context, state) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) => const LegalScreen(
          title: 'Terms & conditions',
          sections: termsSections,
        ),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const LegalScreen(
          title: 'Privacy policy',
          sections: privacySections,
        ),
      ),
      GoRoute(
        path: '/budgets',
        builder: (context, state) => const BudgetsScreen(),
      ),
      GoRoute(
        path: '/bills',
        builder: (context, state) => const BillsScreen(),
      ),
      GoRoute(
        path: '/goals',
        builder: (context, state) => const GoalsScreen(),
      ),
      GoRoute(
        path: '/goals/:id',
        builder: (context, state) =>
            GoalDetailScreen(goalId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/split',
        builder: (context, state) => const SplitScreen(),
      ),
      GoRoute(
        path: '/split/add',
        builder: (context, state) => const SplitFormScreen(),
      ),
      GoRoute(
        path: '/split/friend/:id',
        builder: (context, state) =>
            FriendDetailScreen(friendId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/export',
        builder: (context, state) => const ExportScreen(),
      ),
      GoRoute(
        path: '/transaction',
        // extra: null = new, Txn = edit it, TxnDraft = new but pre-filled
        builder: (context, state) {
          final extra = state.extra;
          return TxnFormScreen(
            existing: extra is Txn ? extra : null,
            draft: extra is TxnDraft ? extra : null,
          );
        },
      ),
            GoRoute(
        path: '/assistant',
        builder: (context, state) => ChatScreen(
          initialQuestion: state.extra is String ? state.extra as String : null,
        ),
      ),
    ],
  );
});
