import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';

class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
    _confirm.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _ready =>
      _password.text.isNotEmpty && _confirm.text.trim() == 'DELETE' && !_busy;

  Future<void> _delete() async {
    final db = ref.read(supabaseProvider);
    final email = db.auth.currentUser?.email;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    if (email == null) {
      setState(() => _error = 'This account has no email sign-in.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    // 1. Make sure it really is the account owner.
    try {
      await db.auth.signInWithPassword(email: email, password: _password.text);
    } on AuthException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'That password is wrong.';
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not check your password. Check your internet.';
      });
      return;
    }

    // 2. Delete on the server (needs admin rights, so it is not done here).
    try {
      await db.functions.invoke('delete-account');
    } on FunctionException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not delete your account (error ${e.status}). '
            'Please try again.';
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach the server. Please try again.';
      });
      return;
    }

    // 3. Clear the local session and leave.
    try {
      await db.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    router.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppColors.red),
                        const SizedBox(width: 8),
                        Text(
                          'This cannot be undone',
                          style: context.tt.titleMedium?.copyWith(
                            color: AppColors.red,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Deleting your account permanently removes:',
                      style: TextStyle(height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    for (final t in const [
                      'Your profile and sign-in',
                      'All accounts, balances and transactions',
                      'Budgets, bills and savings goals',
                      'Your AI usage history',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(left: 6, top: 3),
                        child: Text('•  $t', style: const TextStyle(height: 1.4)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    IconBadge(
                      icon: Icons.file_download_outlined,
                      color: AppColors.orange,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Want a copy first? Export your transactions before '
                        'you delete.',
                        style: TextStyle(fontSize: 13, height: 1.35),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push('/export'),
                      child: const Text('Export'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _password,
                obscureText: _hide,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Your password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Type DELETE to confirm',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                  onPressed: _ready ? _delete : null,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Delete my account forever'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => context.pop(),
                child: const Text('Cancel, keep my account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}