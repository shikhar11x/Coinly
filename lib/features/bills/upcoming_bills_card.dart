import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'bill_models.dart';
import 'bill_providers.dart';

class UpcomingBillsCard extends ConsumerWidget {
  const UpcomingBillsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(billsAutoPostProvider); // adds automatic bills that came due
    final bills = ref.watch(billsProvider).value;
    if (bills == null) return const SizedBox.shrink();

    final today = dateOnly(DateTime.now());

    // No bills at all: a gentle nudge.
    if (bills.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Pressable(
          onTap: () => context.push('/bills'),
          child: AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconBadge(
                  icon: Icons.event_repeat_outlined,
                  color: AppColors.orange,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Never miss a bill', style: context.tt.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        'Add rent, EMIs and subscriptions once.',
                        style: TextStyle(fontSize: 12, color: context.muted),
                      ),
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

    final soon = bills
        .where((b) => b.isActive && b.daysUntil(today) <= 7)
        .toList();
    if (soon.isEmpty) return const SizedBox.shrink();

    final shown = soon.take(3).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Pressable(
        onTap: () => context.push('/bills'),
        child: AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Upcoming bills', style: context.tt.titleSmall),
                  ),
                  Text(
                    soon.length > shown.length
                        ? 'See all (${soon.length})'
                        : 'See all',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final b in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Row(bill: b, today: today),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.bill, required this.today});
  final Bill bill;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final st = billStatus(bill, today, context.muted);
    return Row(
      children: [
        IconBadge(
          icon: iconFromName(bill.categoryIcon),
          color: colorFromHex(bill.categoryColor),
          size: 38,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bill.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              Text(
                st.text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: st.color,
                ),
              ),
            ],
          ),
        ),
        Text(
          '${bill.isIncome ? '+' : ''}${moneyExact.format(bill.amount)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: bill.isIncome ? context.incomeColor : null,
          ),
        ),
      ],
    );
  }
}