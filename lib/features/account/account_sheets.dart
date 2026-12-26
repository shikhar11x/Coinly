import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../auth/auth_providers.dart';

Future<void> _show(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: builder,
  );
}

Future<void> showEditNameSheet(BuildContext context, {required String current}) =>
    _show(context, (_) => _NameSheet(current: current));

Future<void> showChangeEmailSheet(BuildContext context) =>
    _show(context, (_) => const _EmailSheet());

Future<void> showChangePasswordSheet(BuildContext context) =>
    _show(context, (_) => const _PasswordSheet());

// ============================================================
// Shared layout
// ============================================================

class _Shell extends StatelessWidget {
  const _Shell({
    required this.title,
    this.hint,
    required this.children,
    required this.error,
    required this.saving,
    required this.label,
    required this.onSubmit,
  });

  final String title;
  final String? hint;
  final List<Widget> children;
  final String? error;
  final bool saving;
  final String label;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.tt.titleLarge),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                style: TextStyle(fontSize: 13, height: 1.4, color: context.muted),
              ),
            ],
            const SizedBox(height: 16),
            ...children,
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: saving ? null : onSubmit,
                child: saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PwField extends StatefulWidget {
  const _PwField({required this.controller, required this.label});
  final TextEditingController controller;
  final String label;

  @override
  State<_PwField> createState() => _PwFieldState();
}

class _PwFieldState extends State<_PwField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _hide,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: IconButton(
          tooltip: _hide ? 'Show' : 'Hide',
          icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hide = !_hide),
        ),
      ),
    );
  }
}

// ============================================================
// Edit name
// ============================================================

class _NameSheet extends ConsumerStatefulWidget {
  const _NameSheet({required this.current});
  final String current;

  @override
  ConsumerState<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends ConsumerState<_NameSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.current);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your name.');
      return;
    }
    final db = ref.read(supabaseProvider);
    final uid = db.auth.currentUser?.id;
    if (uid == null) {
      setState(() => _error = 'You are signed out. Please sign in again.');
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await db.from('profiles').update({'name': name}).eq('id', uid);
      ref.invalidate(profileProvider);
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Name updated')));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not update your name. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Shell(
      title: 'Edit name',
      error: _error,
      saving: _saving,
      label: 'Save',
      onSubmit: _submit,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 50,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Your name', counterText: ''),
        ),
      ],
    );
  }
}

// ============================================================
// Change email
// ============================================================

class _EmailSheet extends ConsumerStatefulWidget {
  const _EmailSheet();

  @override
  ConsumerState<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends ConsumerState<_EmailSheet> {
  final _email = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim().toLowerCase();
    final auth = ref.read(supabaseProvider).auth;

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (email == auth.currentUser?.email?.toLowerCase()) {
      setState(() => _error = 'That is already your email.');
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await auth.updateUser(UserAttributes(email: email));
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Confirmation sent. Open the link in your inbox to finish '
              'changing your email.',
            ),
            duration: Duration(seconds: 6),
          ),
        );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not change the email. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.read(supabaseProvider).auth.currentUser?.email ?? '';
    return _Shell(
      title: 'Change email',
      hint: 'Current email: $current\nWe will send a confirmation link. Your '
          'email changes only after you open it.',
      error: _error,
      saving: _saving,
      label: 'Send confirmation',
      onSubmit: _submit,
      children: [
        TextField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'New email'),
        ),
      ],
    );
  }
}

// ============================================================
// Change password
// ============================================================

class _PasswordSheet extends ConsumerStatefulWidget {
  const _PasswordSheet();

  @override
  ConsumerState<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends ConsumerState<_PasswordSheet> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = ref.read(supabaseProvider).auth;
    final email = auth.currentUser?.email;

    String? err;
    if (email == null) {
      err = 'This account has no email sign-in.';
    } else if (_current.text.isEmpty) {
      err = 'Enter your current password.';
    } else if (_new.text.length < 8) {
      err = 'Use at least 8 characters for the new password.';
    } else if (_new.text != _confirm.text) {
      err = 'The new passwords do not match.';
    } else if (_new.text == _current.text) {
      err = 'The new password must be different.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // Re-check the current password first.
      try {
        await auth.signInWithPassword(email: email!, password: _current.text);
      } on AuthException {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _error = 'Your current password is wrong.';
        });
        return;
      }

      await auth.updateUser(UserAttributes(password: _new.text));
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Password changed')));
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not change the password. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Shell(
      title: 'Change password',
      error: _error,
      saving: _saving,
      label: 'Change password',
      onSubmit: _submit,
      children: [
        _PwField(controller: _current, label: 'Current password'),
        const SizedBox(height: 12),
        _PwField(controller: _new, label: 'New password (8+ characters)'),
        const SizedBox(height: 12),
        _PwField(controller: _confirm, label: 'Confirm new password'),
      ],
    );
  }
}