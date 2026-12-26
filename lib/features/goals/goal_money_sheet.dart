import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_chip.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'goal_models.dart';
import 'goal_providers.dart';

Future<void> showGoalMoneySheet(
  BuildContext context,
  Goal goal, {
  required bool withdraw,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _MoneySheet(goal: goal, withdraw: withdraw),
  );
}

class _MoneySheet extends ConsumerStatefulWidget {
  const _MoneySheet({required this.goal, required this.withdraw});
  final Goal goal;
  final bool withdraw;

  @override
  ConsumerState<_MoneySheet> createState() => _MoneySheetState();
}

class _MoneySheetState extends ConsumerState<_MoneySheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _set(double v) => setState(() => _amount.text = plainAmount(v));

  Future<void> _submit() async {
    final goal = widget.goal;
    final value = parseAmount(_amount.text);

    String? err;
    if (value == null || value <= 0) {
      err = 'Enter an amount.';
    } else if (value >= 1e11) {
      err = 'That amount is too large.';
    } else if (widget.withdraw && value > goal.saved + 0.0001) {
      err = 'You only have ${moneyExact.format(goal.saved)} saved here.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(goalRepoProvider).addMoney(
            goal.id,
            widget.withdraw ? -value! : value!,
            _note.text,
          );
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              widget.withdraw
                  ? 'Withdrew ${moneyExact.format(value)} from ${goal.name}'
                  : 'Added ${moneyExact.format(value)} to ${goal.name}',
            ),
          ),
        );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.code == '23514'
            ? 'Not enough money saved in this goal.'
            : 'Could not save. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final withdraw = widget.withdraw;
    final accent = colorFromHex(goal.color);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(goalIcon(goal.icon), color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    withdraw ? 'Withdraw from ${goal.name}' : 'Add to ${goal.name}',
                    style: context.tt.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              withdraw
                  ? 'Saved so far: ${moneyExact.format(goal.saved)}'
                  : (goal.isDone
                      ? 'This goal is already complete. You can still add more.'
                      : '${moneyExact.format(goal.remaining)} to go'),
              style: TextStyle(fontSize: 13, color: context.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (withdraw) ...[
                  AppChip(
                    label: 'All',
                    selected: false,
                    onTap: () => _set(goal.saved),
                  ),
                ] else ...[
                  for (final v in const [500, 1000, 5000])
                    AppChip(
                      label: '+₹$v',
                      selected: false,
                      onTap: () =>
                          _set((parseAmount(_amount.text) ?? 0) + v.toDouble()),
                    ),
                  if (!goal.isDone)
                    AppChip(
                      label: 'Remaining',
                      selected: false,
                      onTap: () => _set(goal.remaining),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                counterText: '',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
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
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(withdraw ? 'Withdraw' : 'Add money'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}