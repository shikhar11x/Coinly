import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import 'goal_models.dart';
import 'goal_providers.dart';

Future<void> showGoalSheet(BuildContext context, {Goal? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _GoalSheet(existing: existing),
  );
}

class _GoalSheet extends ConsumerStatefulWidget {
  const _GoalSheet({this.existing});
  final Goal? existing;

  @override
  ConsumerState<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<_GoalSheet> {
  late final TextEditingController _name;
  late final TextEditingController _target;
  DateTime? _date;
  late String _icon;
  late String _color;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _target = TextEditingController(text: e == null ? '' : plainAmount(e.target));
    _date = e?.targetDate;
    _icon = e?.icon ?? 'savings';
    _color = e?.color ?? goalColors.first;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: (_date != null && !_date!.isBefore(today)) ? _date! : today,
      firstDate: today,
      lastDate: DateTime(today.year + 30),
      helpText: 'Target date',
    );
    if (d != null && mounted) setState(() => _date = dateOnly(d));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final target = parseAmount(_target.text);

    String? err;
    if (name.isEmpty) {
      err = 'Give your goal a name.';
    } else if (target == null || target <= 0) {
      err = 'Enter a target amount.';
    } else if (target >= 1e11) {
      err = 'That amount is too large.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final editing = widget.existing != null;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(goalRepoProvider).save(
            existing: widget.existing,
            name: name,
            target: target!,
            targetDate: _date,
            icon: _icon,
            color: _color,
          );
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(editing ? 'Goal updated' : 'Goal created')),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the goal. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this goal?'),
        content: const Text(
          'Its savings history will be deleted too. Your accounts are not '
          'affected.',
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
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(goalRepoProvider).delete(widget.existing!.id);
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Goal deleted')));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not delete the goal.';
      });
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(left: 2, top: 18, bottom: 8),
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

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final accent = colorFromHex(_color);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(editing ? 'Edit goal' : 'New goal', style: context.tt.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Goal name',
                hintText: 'Goa trip, New phone, Emergency fund',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Target amount',
                prefixText: '₹ ',
              ),
            ),
            _label('TARGET DATE (OPTIONAL)'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(
                      _date == null
                          ? 'No deadline'
                          : DateFormat('EEE, d MMM y').format(_date!),
                    ),
                  ),
                ),
                if (_date != null)
                  IconButton(
                    tooltip: 'Remove date',
                    onPressed: () => setState(() => _date = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
            _label('ICON'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final e in goalIcons.entries)
                  _Swatch(
                    selected: _icon == e.key,
                    color: accent,
                    onTap: () => setState(() => _icon = e.key),
                    child: Icon(
                      e.value,
                      size: 22,
                      color: _icon == e.key ? accent : context.muted,
                    ),
                  ),
              ],
            ),
            _label('COLOUR'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in goalColors)
                  _Swatch(
                    selected: _color == c,
                    color: colorFromHex(c),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colorFromHex(c),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(editing ? 'Save changes' : 'Create goal'),
              ),
            ),
            if (editing)
              Center(
                child: TextButton.icon(
                  onPressed: _saving ? null : _delete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.red,
                    size: 18,
                  ),
                  label: const Text(
                    'Delete goal',
                    style: TextStyle(color: AppColors.red),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.selected,
    required this.color,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? color.withValues(alpha: 0.14) : null,
          border: Border.all(
            color: selected ? color : context.cs.outline,
            width: selected ? 2 : 1,
          ),
        ),
        child: child,
      ),
    );
  }
}