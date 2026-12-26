import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/app_chip.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import '../transactions/txn_models.dart';
import 'bill_models.dart';
import 'bill_providers.dart';

Future<void> showBillSheet(BuildContext context, {Bill? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _BillSheet(existing: existing),
  );
}

class _BillSheet extends ConsumerStatefulWidget {
  const _BillSheet({this.existing});
  final Bill? existing;

  @override
  ConsumerState<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends ConsumerState<_BillSheet> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late TxnType _type;
  String? _categoryId;
  String? _accountId;
  late BillFrequency _freq;
  late DateTime _due;
  late bool _auto;
  late int _remind;
  late bool _active;

  bool _saving = false;
  String? _error;

  static const _remindOptions = [0, 1, 2, 3, 7];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _amount = TextEditingController(
      text: e == null
          ? ''
          : (e.amount == e.amount.roundToDouble()
              ? e.amount.toStringAsFixed(0)
              : e.amount.toStringAsFixed(2)),
    );
    _type = e?.type ?? TxnType.expense;
    _categoryId = e?.categoryId;
    _accountId = e?.accountId;
    _freq = e?.frequency ?? BillFrequency.monthly;
    _due = e?.nextDue ?? dateOnly(DateTime.now());
    _auto = e?.autoPost ?? false;
    _remind = e?.remindDays ?? 1;
    _active = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      helpText: widget.existing == null ? 'First due date' : 'Next due date',
    );
    if (d != null && mounted) setState(() => _due = dateOnly(d));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final amount = double.tryParse(_amount.text.trim());

    String? err;
    if (title.isEmpty) {
      err = 'Enter a name for this bill.';
    } else if (amount == null || amount <= 0) {
      err = 'Enter a valid amount.';
    } else if (amount >= 1e11) {
      err = 'That amount is too large.';
    } else if (_categoryId == null) {
      err = 'Pick a category.';
    } else if (_accountId == null) {
      err = 'Pick an account.';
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
      await ref.read(billRepoProvider).save(
            existing: widget.existing,
            title: title,
            amount: amount!,
            type: _type,
            categoryId: _categoryId!,
            accountId: _accountId!,
            frequency: _freq,
            nextDue: _due,
            autoPost: _auto,
            remindDays: _remind,
            isActive: _active,
          );
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(editing ? 'Bill updated' : 'Bill added')),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save this bill. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this bill?'),
        content: const Text(
          'Transactions already created from it stay in your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.red),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(billRepoProvider).delete(widget.existing!.id);
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Bill deleted')));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not delete this bill.';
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
    final cats = ref.watch(billCategoriesProvider);
    final accts = ref.watch(billAccountsProvider);

    // Pre-select the default account for a new bill.
    final accList = accts.value;
    if (_accountId == null && accList != null && accList.isNotEmpty) {
      _accountId = accList
          .firstWhere((a) => a.isDefault, orElse: () => accList.first)
          .id;
    }

    final isIncome = _type == TxnType.income;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              editing ? 'Edit bill' : 'New bill',
              style: context.tt.titleLarge,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<TxnType>(
                segments: const [
                  ButtonSegment(
                    value: TxnType.expense,
                    label: Text('Expense'),
                    icon: Icon(Icons.north_east_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: TxnType.income,
                    label: Text('Income'),
                    icon: Icon(Icons.south_west_rounded, size: 16),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _categoryId = null; // categories differ by type
                }),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.words,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: isIncome ? 'Salary, Rent received' : 'Rent, Netflix, Car EMI',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
              ),
            ),

            _label('CATEGORY'),
            cats.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(
                'Could not load categories.',
                style: TextStyle(color: context.muted),
              ),
              data: (all) {
                final list = all.where((c) => c.type == _type.name).toList();
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in list)
                      AppChip(
                        icon: iconFromName(c.icon),
                        iconColor: colorFromHex(c.color),
                        label: c.name,
                        selected: _categoryId == c.id,
                        onTap: () => setState(() => _categoryId = c.id),
                      ),
                  ],
                );
              },
            ),

            _label(isIncome ? 'CREDIT TO' : 'PAY FROM'),
            accts.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(
                'Could not load accounts.',
                style: TextStyle(color: context.muted),
              ),
              data: (list) => list.isEmpty
                  ? Text(
                      'Add an account first (Profile → Accounts).',
                      style: TextStyle(color: context.muted),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in list)
                          AppChip(
                            label: a.name,
                            selected: _accountId == a.id,
                            onTap: () => setState(() => _accountId = a.id),
                          ),
                      ],
                    ),
            ),

            _label('REPEATS'),
            Wrap(
              spacing: 8,
              children: [
                for (final f in BillFrequency.values)
                  AppChip(
                    label: f.label,
                    selected: _freq == f,
                    onTap: () => setState(() => _freq = f),
                  ),
              ],
            ),

            _label(editing ? 'NEXT DUE DATE' : 'FIRST DUE DATE'),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(DateFormat('EEE, d MMM y').format(_due)),
            ),

            _label('REMIND ME'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in _remindOptions)
                  AppChip(
                    label: d == 0
                        ? 'On due day'
                        : '$d ${d == 1 ? 'day' : 'days'} before',
                    selected: _remind == d,
                    onTap: () => setState(() => _remind = d),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                'Phone notifications arrive in the next step.',
                style: TextStyle(fontSize: 11.5, color: context.muted),
              ),
            ),

            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add transaction automatically'),
              subtitle: const Text(
                'Created on the due date, the next time you open the app.',
              ),
              value: _auto,
              onChanged: (v) => setState(() => _auto = v),
            ),
            if (editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                subtitle: const Text('Turn off to pause this bill.'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),

            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 16),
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
                    : Text(editing ? 'Save changes' : 'Add bill'),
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
                    'Delete bill',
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