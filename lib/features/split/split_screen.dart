import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'friend_sheet.dart';
import 'split_models.dart';
import 'split_providers.dart';

class SplitScreen extends ConsumerWidget {
  const SplitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Split expenses'),
        actions: [
          IconButton(
            tooltip: 'Add a friend',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => showFriendSheet(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final list = friends.value;
          if (list == null || list.isEmpty) {
            showFriendSheet(context); // you need a friend before a split
          } else {
            context.push('/split/add');
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add expense'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: friends.when(
            loading: () => ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Skeleton(height: 96, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 72, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 72, radius: 22),
              ],
            ),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 40, color: context.muted),
                  const SizedBox(height: 12),
                  const Text('Could not load your friends.'),
                  TextButton(
                    onPressed: () => ref.invalidate(friendBalancesProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (list) => list.isEmpty
                ? const _Empty()
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(friendBalancesProvider);
                      await ref.read(friendBalancesProvider.future);
                    },
                    child: _FriendList(list),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(
              icon: Icons.groups_rounded,
              color: const Color(0xFF42A5F5),
              size: 64,
            ),
            const SizedBox(height: 18),
            Text('Split with friends', style: context.tt.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Add the people you share costs with, then split a bill in a '
              'few taps. Coinly keeps track of who owes what.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: context.muted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => showFriendSheet(context),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Add your first friend'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendList extends StatelessWidget {
  const _FriendList(this.friends);
  final List<FriendBalance> friends;

  @override
  Widget build(BuildContext context) {
    final owed = friends
        .where((f) => f.owesYou)
        .fold<double>(0, (s, f) => s + f.balance);
    final owe = friends
        .where((f) => f.youOwe)
        .fold<double>(0, (s, f) => s - f.balance);

    // People with an open balance first, largest first.
    final sorted = [...friends]..sort((a, b) {
        if (a.settled != b.settled) return a.settled ? 1 : -1;
        return b.balance.abs().compareTo(a.balance.abs());
      });

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: _Total(
                  label: 'You are owed',
                  value: moneyExact.format(owed),
                  color: context.incomeColor,
                ),
              ),
              Container(width: 1, height: 40, color: context.cs.outline),
              const SizedBox(width: 18),
              Expanded(
                child: _Total(
                  label: 'You owe',
                  value: moneyExact.format(owe),
                  color: AppColors.red,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final f in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _FriendTile(f),
          ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: context.muted)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile(this.friend);
  final FriendBalance friend;

  @override
  Widget build(BuildContext context) {
    final f = friend;
    final color = avatarColor(f.name);

    final String status;
    final Color statusColor;
    final String amount;
    if (f.settled) {
      status = 'Settled up';
      statusColor = context.muted;
      amount = '';
    } else if (f.owesYou) {
      status = 'owes you';
      statusColor = context.incomeColor;
      amount = moneyExact.format(f.balance);
    } else {
      status = 'you owe';
      statusColor = AppColors.red;
      amount = moneyExact.format(-f.balance);
    }

    return Pressable(
      onTap: () => context.push('/split/friend/${f.id}'),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: color.withValues(alpha: 0.16),
              child: Text(
                initialOf(f.name),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                f.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
                if (amount.isNotEmpty)
                  Text(
                    amount,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}