import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'friend_sheet.dart';
import 'settle_sheet.dart';
import 'split_models.dart';
import 'split_providers.dart';

class FriendDetailScreen extends ConsumerWidget {
  const FriendDetailScreen({super.key, required this.friendId});
  final String friendId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(friendBalancesProvider);
    FriendBalance? friend;
    for (final f in all.value ?? const <FriendBalance>[]) {
      if (f.id == friendId) friend = f;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(friend?.name ?? 'Friend'),
        actions: [
          if (friend != null)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'rename'
                  ? showFriendSheet(
                      context,
                      friendId: friend!.id,
                      currentName: friend.name,
                    )
                  : _deleteFriend(context, ref, friend!),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete friend')),
              ],
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: friend == null
              ? Center(
                  child: all.isLoading
                      ? const CircularProgressIndicator()
                      : const Text('This friend no longer exists.'),
                )
              : _Body(friend),
        ),
      ),
    );
  }

  Future<void> _deleteFriend(
    BuildContext context,
    WidgetRef ref,
    FriendBalance f,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${f.name}?'),
        content: const Text(
          'You can only delete a friend who has no split history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(splitRepoProvider).deleteFriend(f.id);
      nav.pop();
    } on PostgrestException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e.code == '23503'
                  ? 'Cannot delete: there is split history with ${f.name}.'
                  : 'Could not delete the friend.',
            ),
          ),
        );
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Could not delete the friend.')));
    }
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.f);
  final FriendBalance f;

  Future<void> _remind(BuildContext context) async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'Hi ${f.name}, a friendly reminder: you owe me '
            '${moneyExact.format(f.balance)} for our shared expenses. Thanks!',
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, LedgerEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.isSettlement ? 'Remove this settlement?' : 'Delete this split?'),
        content: Text(
          e.isSettlement
              ? 'The balance with ${f.name} goes back. The transaction it '
                  'created stays in Activity, so delete it there too if '
                  'needed.'
              : 'This removes the whole split, including other friends\' '
                  'shares. A transaction it created stays in Activity.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = ref.read(splitRepoProvider);
      if (e.isSettlement) {
        await repo.deleteSettlement(e.id);
      } else {
        await repo.deleteSplit(e.id);
      }
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Could not remove it.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(friendLedgerProvider(f.id));
    final color = avatarColor(f.name);

    final String headline;
    final Color headColor;
    if (f.settled) {
      headline = 'All settled up';
      headColor = context.incomeColor;
    } else if (f.owesYou) {
      headline = '${f.name} owes you';
      headColor = context.incomeColor;
    } else {
      headline = 'You owe ${f.name}';
      headColor = AppColors.red;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: color.withValues(alpha: 0.16),
                child: Text(
                  initialOf(f.name),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                headline,
                style: TextStyle(fontSize: 14, color: context.muted),
              ),
              if (!f.settled) ...[
                const SizedBox(height: 4),
                Text(
                  moneyExact.format(f.balance.abs()),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: headColor,
                  ),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Icon(Icons.check_circle_rounded, color: headColor, size: 34),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => showSettleSheet(context, f),
                icon: const Icon(Icons.handshake_outlined),
                label: const Text('Settle up'),
              ),
            ),
            if (f.owesYou) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _remind(context),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Remind'),
                ),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
          child: Text(
            'HISTORY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: context.muted,
            ),
          ),
        ),
        ledger.when(
          loading: () => const Skeleton(height: 64, radius: 18),
          error: (_, _) => Text(
            'Could not load the history.',
            style: TextStyle(color: context.muted),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Nothing here yet. Add an expense to start.',
                    style: TextStyle(color: context.muted),
                  ),
                )
              : Column(
                  children: [
                    for (final e in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                          child: Row(
                            children: [
                              Icon(
                                e.isSettlement
                                    ? Icons.handshake_outlined
                                    : Icons.receipt_long_outlined,
                                size: 20,
                                color: context.muted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      DateFormat('d MMM y').format(e.date),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: context.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${e.delta >= 0 ? '+' : '-'}'
                                '${moneyExact.format(e.delta.abs())}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: e.delta >= 0
                                      ? context.incomeColor
                                      : AppColors.red,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: context.muted,
                                ),
                                onPressed: () => _remove(context, ref, e),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10, left: 4),
          child: Text(
            'Green means ${f.name} owes you more. Red means they owe you less.',
            style: TextStyle(fontSize: 11.5, color: context.muted),
          ),
        ),
      ],
    );
  }
}