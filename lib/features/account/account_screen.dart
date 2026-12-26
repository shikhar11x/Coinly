import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/supabase.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../auth/auth_providers.dart';
import 'account_sheets.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref
            .watch(profileProvider)
            .whenOrNull(data: (p) => (p?['name'] as String?)?.trim()) ??
        '';
    final email = ref.watch(supabaseProvider).auth.currentUser?.email ?? '';
    final initial = (name.isNotEmpty ? name : (email.isNotEmpty ? email : '?'))
        .substring(0, 1)
        .toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Account & privacy')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.green.withValues(alpha: 0.16),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Your account' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: context.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const _Label('ACCOUNT'),
              _Group(
                children: [
                  _Tile(
                    icon: Icons.person_outline_rounded,
                    color: AppColors.green,
                    title: 'Edit name',
                    subtitle: name.isEmpty ? 'Add your name' : name,
                    onTap: () => showEditNameSheet(context, current: name),
                  ),
                  _Tile(
                    icon: Icons.alternate_email_rounded,
                    color: const Color(0xFF42A5F5),
                    title: 'Change email',
                    subtitle: email,
                    onTap: () => showChangeEmailSheet(context),
                  ),
                  _Tile(
                    icon: Icons.lock_outline_rounded,
                    color: AppColors.orange,
                    title: 'Change password',
                    onTap: () => showChangePasswordSheet(context),
                  ),
                ],
              ),
              const _Label('LEGAL'),
              _Group(
                children: [
                  _Tile(
                    icon: Icons.privacy_tip_outlined,
                    color: const Color(0xFFAB47BC),
                    title: 'Privacy policy',
                    onTap: () => context.push('/privacy'),
                  ),
                  _Tile(
                    icon: Icons.description_outlined,
                    color: const Color(0xFF26A69A),
                    title: 'Terms & conditions',
                    onTap: () => context.push('/terms'),
                  ),
                ],
              ),
              const _Label('DANGER ZONE'),
              _Group(
                children: [
                  _Tile(
                    icon: Icons.delete_forever_outlined,
                    color: AppColors.red,
                    title: 'Delete account',
                    subtitle: 'Permanently remove your account and data',
                    danger: true,
                    onTap: () => context.push('/account/delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: context.muted,
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 68, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.danger = false,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              IconBadge(icon: icon, color: color, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: danger ? AppColors.red : null,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: context.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.muted),
            ],
          ),
        ),
      ),
    );
  }
}