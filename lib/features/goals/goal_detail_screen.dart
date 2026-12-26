import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'goal_form_sheet.dart';
import 'goal_models.dart';
import 'goal_money_sheet.dart';
import 'goal_providers.dart';

const double _maxW = 560;

class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});
  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    Goal? goal;
    for (final g in goals.value ?? const <Goal>[]) {
      if (g.id == goalId) goal = g;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(goal?.name ?? 'Goal'),
        actions: [
          if (goal != null)
            IconButton(
              tooltip: 'Edit goal',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showGoalSheet(context, existing: goal),
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: goal == null
              ? Center(
                  child: goals.isLoading
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('This goal no longer exists.'),
                            TextButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              child: const Text('Go back'),
                            ),
                          ],
                        ),
                )
              : _Body(goal),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.goal);
  final Goal goal;

  Future<void> _undo(BuildContext context, WidgetRef ref, GoalContribution c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this entry?'),
        content: Text(
          c.isWithdrawal
              ? 'The ${moneyExact.format(-c.amount)} you withdrew will be '
                  'added back to this goal.'
              : 'The ${moneyExact.format(c.amount)} you added will be '
                  'taken out of this goal.',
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
      await ref.read(goalRepoProvider).deleteContribution(c.id);
    } on PostgrestException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e.code == '23514'
                  ? 'Cannot remove it: that money is already withdrawn.'
                  : 'Could not remove the entry.',
            ),
          ),
        );
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Could not remove the entry.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(DateTime.now());
    final accent = colorFromHex(goal.color);
    final history = ref.watch(goalContributionsProvider(goal.id));
    final suggest = goal.suggestedMonthly(today);
    final days = goal.daysLeft(today);
    final pct = (goal.progress * 100).floor();

    final String? deadline = goal.targetDate == null
        ? null
        : (days! < 0
            ? 'Deadline was ${DateFormat('d MMM y').format(goal.targetDate!)}'
            : days == 0
                ? 'Deadline is today'
                : '$days ${days == 1 ? 'day' : 'days'} left · '
                    '${DateFormat('d MMM y').format(goal.targetDate!)}');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBadge(icon: goalIcon(goal.icon), color: accent, size: 52),
                  const Spacer(),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  moneyWhole.format(goal.saved),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
              ),
              Text(
                'saved of ${moneyWhole.format(goal.target)}',
                style: TextStyle(fontSize: 13, color: context.muted),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: goal.progress,
                  minHeight: 10,
                  color: accent,
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 14),
              if (goal.isDone)
                Text(
                  'Goal reached 🎉',
                  style: TextStyle(fontWeight: FontWeight.w800, color: accent),
                )
              else ...[
                Text(
                  '${moneyWhole.format(goal.remaining)} to go',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (deadline != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    deadline,
                    style: TextStyle(fontSize: 12.5, color: context.muted),
                  ),
                ],
                if (suggest != null && (days ?? 0) > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Save ${moneyWhole.format(suggest)} a month to get there '
                    'on time.',
                    style: TextStyle(fontSize: 12.5, color: context.muted),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    showGoalMoneySheet(context, goal, withdraw: false),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add money'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: goal.saved <= 0
                    ? null
                    : () => showGoalMoneySheet(context, goal, withdraw: true),
                icon: const Icon(Icons.remove_rounded),
                label: const Text('Withdraw'),
              ),
            ),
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
        history.when(
          loading: () => const Skeleton(height: 64, radius: 18),
          error: (_, _) => Text(
            'Could not load the history.',
            style: TextStyle(color: context.muted),
          ),
          data: (list) => list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'No entries yet. Tap "Add money" to start.',
                    style: TextStyle(color: context.muted),
                  ),
                )
              : Column(
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                          child: Row(
                            children: [
                              Icon(
                                c.isWithdrawal
                                    ? Icons.south_west_rounded
                                    : Icons.north_east_rounded,
                                size: 18,
                                color: c.isWithdrawal
                                    ? AppColors.red
                                    : context.incomeColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (c.note != null && c.note!.isNotEmpty)
                                          ? c.note!
                                          : (c.isWithdrawal ? 'Withdrawn' : 'Added'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      DateFormat('d MMM y, h:mm a')
                                          .format(c.createdAt),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: context.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${c.isWithdrawal ? '-' : '+'}'
                                '${moneyExact.format(c.amount.abs())}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.isWithdrawal
                                      ? AppColors.red
                                      : context.incomeColor,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove entry',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: context.muted,
                                ),
                                onPressed: () => _undo(context, ref, c),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}