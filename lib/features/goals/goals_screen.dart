import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'goal_form_sheet.dart';
import 'goal_models.dart';
import 'goal_money_sheet.dart';
import 'goal_providers.dart';

const double _maxW = 560;

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Savings goals')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showGoalSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New goal'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: goals.when(
            loading: () => ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Skeleton(height: 96, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 150, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 150, radius: 22),
              ],
            ),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 40, color: context.muted),
                  const SizedBox(height: 12),
                  const Text('Could not load your goals.'),
                  TextButton(
                    onPressed: () => ref.invalidate(goalsProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (list) => list.isEmpty
                ? const _Empty()
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(goalsProvider);
                      await ref.read(goalsProvider.future);
                    },
                    child: _GoalList(list),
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
              icon: Icons.savings_rounded,
              color: AppColors.green,
              size: 64,
            ),
            const SizedBox(height: 18),
            Text('No goals yet', style: context.tt.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Saving for a trip, a phone or an emergency fund? '
              'Set a target and track every rupee.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: context.muted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => showGoalSheet(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create your first goal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalList extends StatelessWidget {
  const _GoalList(this.all);
  final List<Goal> all;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());

    // Unfinished goals first.
    final sorted = [...all]..sort((a, b) {
        if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
        return 0;
      });

    final totalSaved = all.fold<double>(0, (s, g) => s + g.saved);
    final totalTarget = all.fold<double>(0, (s, g) => s + g.target);
    final doneCount = all.where((g) => g.isDone).length;
    final overall = totalTarget <= 0
        ? 0.0
        : (totalSaved / totalTarget).clamp(0.0, 1.0).toDouble();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total saved',
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  moneyWhole.format(totalSaved),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: overall,
                  minHeight: 8,
                  color: AppColors.green,
                  backgroundColor: AppColors.green.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'of ${moneyWhole.format(totalTarget)} across ${all.length} '
                '${all.length == 1 ? 'goal' : 'goals'}'
                '${doneCount > 0 ? ' · $doneCount reached' : ''}',
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final g in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _GoalCard(g, today),
          ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.goal, this.today);
  final Goal goal;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final accent = colorFromHex(goal.color);
    final pct = (goal.progress * 100).floor();
    final suggest = goal.suggestedMonthly(today);
    final days = goal.daysLeft(today);

    final String hint;
    if (goal.isDone) {
      hint = 'Goal reached 🎉';
    } else if (suggest != null && days != null) {
      hint = days <= 0
          ? 'Deadline passed · ${moneyWhole.format(goal.remaining)} to go'
          : 'Save ${moneyWhole.format(suggest)}/month to finish by '
              '${DateFormat('d MMM y').format(goal.targetDate!)}';
    } else {
      hint = '${moneyWhole.format(goal.remaining)} to go';
    }

    return Pressable(
      onTap: () => context.push('/goals/${goal.id}'),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: goalIcon(goal.icon), color: accent, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        goal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${moneyWhole.format(goal.saved)} of '
                        '${moneyWhole.format(goal.target)}',
                        style: TextStyle(fontSize: 12.5, color: context.muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 8,
                color: accent,
                backgroundColor: accent.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hint,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: goal.isDone ? FontWeight.w700 : FontWeight.w500,
                color: goal.isDone ? accent : context.muted,
              ),
            ),
            if (!goal.isDone) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: () =>
                      showGoalMoneySheet(context, goal, withdraw: false),
                  child: const Text('Add money'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}