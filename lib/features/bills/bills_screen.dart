import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'bill_form_sheet.dart';
import 'bill_models.dart';
import 'bill_providers.dart';

const double _maxW = 560;

class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(billsAutoPostProvider); // adds automatic bills that came due
    final bills = ref.watch(billsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Bills & subscriptions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showBillSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add bill'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: bills.when(
            loading: () => ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Skeleton(height: 96, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 84, radius: 22),
                SizedBox(height: 12),
                Skeleton(height: 84, radius: 22),
              ],
            ),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, size: 40, color: context.muted),
                  const SizedBox(height: 12),
                  const Text('Could not load your bills.'),
                  TextButton(
                    onPressed: () => ref.invalidate(billsProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (list) => list.isEmpty
                ? const _Empty()
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(billsProvider);
                      await ref.read(billsProvider.future);
                    },
                    child: _BillList(list),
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
              icon: Icons.event_repeat_outlined,
              color: AppColors.orange,
              size: 64,
            ),
            const SizedBox(height: 18),
            Text('No bills yet', style: context.tt.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Add rent, EMIs, subscriptions or salary once. '
              'Coinly will remind you and log them for you.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: context.muted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => showBillSheet(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add your first bill'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillList extends StatelessWidget {
  const _BillList(this.all);
  final List<Bill> all;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final active = all.where((b) => b.isActive).toList();
    final due = active.where((b) => b.daysUntil(today) <= 0).toList();
    final upcoming = active.where((b) => b.daysUntil(today) > 0).toList();
    final paused = all.where((b) => !b.isActive).toList();

    final expenses = active.where((b) => !b.isIncome);
    final monthly = expenses.fold<double>(0, (s, b) => s + b.monthlyAmount);
    final next7 = expenses.where((b) => b.daysUntil(today) <= 7).toList();
    final next7Total = next7.fold<double>(0, (s, b) => s + b.amount);

    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Text(
            t,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: context.muted,
            ),
          ),
        );

    Widget tiles(List<Bill> l) => Column(
          children: [
            for (final b in l)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _BillTile(key: ValueKey(b.id), bill: b, today: today),
              ),
          ],
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Monthly commitments',
                  value: moneyExact.format(monthly),
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Due in 7 days',
                  value: next7.isEmpty
                      ? 'Nothing'
                      : '${moneyExact.format(next7Total)} · ${next7.length}',
                  color: next7.isEmpty ? null : AppColors.orange,
                ),
              ),
            ],
          ),
        ),
        if (due.isNotEmpty) ...[label('DUE NOW'), tiles(due)],
        if (upcoming.isNotEmpty) ...[label('UPCOMING'), tiles(upcoming)],
        if (paused.isNotEmpty) ...[label('PAUSED'), tiles(paused)],
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: context.muted)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _BillTile extends ConsumerStatefulWidget {
  const _BillTile({super.key, required this.bill, required this.today});
  final Bill bill;
  final DateTime today;

  @override
  ConsumerState<_BillTile> createState() => _BillTileState();
}

class _BillTileState extends ConsumerState<_BillTile> {
  bool _busy = false;

  Future<void> _settle({required bool post}) async {
    if (_busy) return;
    final b = widget.bill;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(billRepoProvider);

    void toast(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    setState(() => _busy = true);
    try {
      await repo.settle(
        billId: b.id,
        due: b.nextDue,
        post: post,
        on: dateOnly(DateTime.now()),
      );
      toast(
        post
            ? '${b.isIncome ? 'Marked as received' : 'Marked as paid'}: ${b.title}'
            : 'Skipped ${b.title} for this period',
      );
    } on PostgrestException catch (e) {
      if (e.message.contains('bill_changed')) {
        toast('This bill was already updated. Refreshing.');
        repo.refreshBills();
      } else {
        toast('Could not update the bill. Please try again.');
      }
    } catch (_) {
      toast('Could not update the bill. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bill;
    final st = billStatus(b, widget.today, context.muted);
    final showActions = b.isActive && st.isDue;

    return Opacity(
      opacity: b.isActive ? 1 : 0.55,
      child: Pressable(
        onTap: () => showBillSheet(context, existing: b),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  IconBadge(
                    icon: iconFromName(b.categoryIcon),
                    color: colorFromHex(b.categoryColor),
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${b.frequency.label} · ${b.accountName}'
                          '${b.autoPost ? ' · Auto' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${b.isIncome ? '+' : ''}${moneyExact.format(b.amount)}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: b.isIncome ? context.incomeColor : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        b.isActive
                            ? st.text
                            : 'Paused',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: b.isActive ? st.color : context.muted,
                        ),
                      ),
                      if (b.isActive && !st.isDue)
                        Text(
                          DateFormat('d MMM').format(b.nextDue),
                          style: TextStyle(fontSize: 11, color: context.muted),
                        ),
                    ],
                  ),
                ],
              ),
              if (showActions) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: _busy ? null : () => _settle(post: true),
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(b.isIncome ? 'Mark received' : 'Mark paid'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _settle(post: false),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}