import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_chip.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../bills/bill_providers.dart' show billAccountsProvider;
import 'split_models.dart';
import 'split_providers.dart';

Future<void> showSettleSheet(BuildContext context, FriendBalance friend) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _SettleSheet(friend: friend),
  );
}

class _SettleSheet extends ConsumerStatefulWidget {
  const _SettleSheet({required this.friend});
  final FriendBalance friend;

  @override
  ConsumerState<_SettleSheet> createState() => _SettleSheetState();
}

class _SettleSheetState extends ConsumerState<_SettleSheet> {
  late final TextEditingController _amount;
  late bool _received; // true: they pay you. false: you pay them.
  String? _accountId;
  DateTime _date = dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final f = widget.friend;
    _received = !f.youOwe;
    _amount = TextEditingController(
      text: f.settled ? '' : plainAmount(f.balance.abs()),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: dateOnly(now),
    );
    if (d != null && mounted) setState(() => _date = dateOnly(d));
  }

  Future<void> _submit() async {
    final amount = parseAmount(_amount.text);

    String? err;
    if (amount == null || amount <= 0) {
      err = 'Enter an amount.';
    } else if (amount >= 1e11) {
      err = 'That amount is too large.';
    } else if (_accountId == null) {
      err = 'Pick an account.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(splitRepoProvider).settle(
            friendId: widget.friend.id,
            amount: amount!,
            received: _received,
            accountId: _accountId!,
            date: _date,
          );
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _received
                  ? '${widget.friend.name} paid you ${moneyExact.format(amount)}'
                  : 'You paid ${widget.friend.name} ${moneyExact.format(amount)}',
            ),
          ),
        );
    } on PostgrestException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Please try again.';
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
    final f = widget.friend;
    final accounts = ref.watch(billAccountsProvider);

    final list = accounts.value;
    if (_accountId == null && list != null && list.isNotEmpty) {
      _accountId =
          list.firstWhere((a) => a.isDefault, orElse: () => list.first).id;
    }

    final status = f.settled
        ? 'You are all settled up with ${f.name}.'
        : f.owesYou
            ? '${f.name} owes you ${moneyExact.format(f.balance)}.'
            : 'You owe ${f.name} ${moneyExact.format(-f.balance)}.';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Settle up with ${f.name}', style: context.tt.titleLarge),
            const SizedBox(height: 6),
            Text(status, style: TextStyle(fontSize: 13, color: context.muted)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('They paid me')),
                  ButtonSegment(value: false, label: Text('I paid them')),
                ],
                selected: {_received},
                onSelectionChanged: (s) => setState(() => _received = s.first),
              ),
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
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 18, bottom: 8),
              child: Text(
                _received ? 'RECEIVED IN' : 'PAID FROM',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: context.muted,
                ),
              ),
            ),
            accounts.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(
                'Could not load accounts.',
                style: TextStyle(color: context.muted),
              ),
              data: (l) => l.isEmpty
                  ? Text(
                      'Add an account first (Profile → Accounts).',
                      style: TextStyle(color: context.muted),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in l)
                          AppChip(
                            label: a.name,
                            selected: _accountId == a.id,
                            onTap: () => setState(() => _accountId = a.id),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(DateFormat('EEE, d MMM y').format(_date)),
            ),
            const SizedBox(height: 10),
            Text(
              'This adds ${_received ? 'an income' : 'an expense'} to the '
              'account you picked, so your balance stays correct.',
              style: TextStyle(fontSize: 12, height: 1.4, color: context.muted),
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
                    : const Text('Save settlement'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}