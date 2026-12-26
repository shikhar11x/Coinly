

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_chip.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/ui_kit.dart';
import '../bills/bill_providers.dart'
    show billAccountsProvider, billCategoriesProvider;
import 'split_models.dart';
import 'split_providers.dart';

const _me = 'me';

class SplitFormScreen extends ConsumerStatefulWidget {
  const SplitFormScreen({super.key});

  @override
  ConsumerState<SplitFormScreen> createState() => _SplitFormScreenState();
}

class _SplitFormScreenState extends ConsumerState<SplitFormScreen> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());

  String? _paidBy; // null = you
  bool _includeMe = true;
  final Set<String> _picked = {};

  bool _exact = false;
  final Map<String, TextEditingController> _exactCtl = {};

  bool _record = true;
  String? _categoryId;
  String? _accountId;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    for (final c in _exactCtl.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctl(String id) => _exactCtl.putIfAbsent(id, () {
        final c = TextEditingController();
        c.addListener(() {
          if (mounted) setState(() {});
        });
        return c;
      });

  /// Who shares this bill: 'me' and/or friend ids.
  List<String> get _participants {
    if (_paidBy != null) return [_me, _paidBy!]; // between you and the payer
    return [if (_includeMe) _me, ..._picked];
  }

  int get _totalCents => toCents(parseAmount(_amount.text) ?? 0);

  List<int> get _shareCents {
    final parts = _participants;
    if (!_exact) return equalCents(_totalCents, parts.length);
    return [for (final p in parts) toCents(parseAmount(_ctl(p).text) ?? 0)];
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

  Future<void> _save(Map<String, String> names) async {
    final title = _title.text.trim();
    final total = parseAmount(_amount.text);
    final parts = _participants;
    final cents = _shareCents;

    String? err;
    if (title.isEmpty) {
      err = 'Enter a title, like "Dinner".';
    } else if (total == null || total <= 0) {
      err = 'Enter the total amount.';
    } else if (total >= 1e11) {
      err = 'That amount is too large.';
    } else if (parts.where((p) => p != _me).isEmpty) {
      err = 'Pick at least one friend to split with.';
    } else if (cents.fold<int>(0, (a, b) => a + b) != _totalCents) {
      err = 'The amounts must add up to ${moneyExact.format(total)}.';
    } else if (_paidBy == null && _record && _accountId == null) {
      err = 'Pick the account you paid from.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final record = _paidBy == null && _record;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(splitRepoProvider).addSplit(
            title: title,
            total: total!,
            paidBy: _paidBy,
            date: _date,
            accountId: record ? _accountId : null,
            categoryId: record ? _categoryId : null,
            shares: [
              for (var i = 0; i < parts.length; i++)
                {
                  'friend_id': parts[i] == _me ? null : parts[i],
                  'amount': cents[i] / 100,
                },
            ],
          );
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Expense split')));
    } on PostgrestException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the split. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save the split. Please try again.';
      });
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(left: 2, top: 22, bottom: 10),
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
    final friends = ref.watch(friendBalancesProvider).value ?? const [];
    final names = <String, String>{
      _me: 'You',
      for (final f in friends) f.id: f.name,
    };

    final accounts = ref.watch(billAccountsProvider);
    final cats = ref.watch(billCategoriesProvider);
    final accList = accounts.value;
    if (_accountId == null && accList != null && accList.isNotEmpty) {
      _accountId =
          accList.firstWhere((a) => a.isDefault, orElse: () => accList.first).id;
    }

    final parts = _participants;
    final cents = _shareCents;
    final assigned = cents.fold<int>(0, (a, b) => a + b);
    final left = _totalCents - assigned;

    return Scaffold(
      appBar: AppBar(title: const Text('Split an expense')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              TextField(
                controller: _title,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What was it for?',
                  hintText: 'Dinner, Cab, Rent, Movie',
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
                  labelText: 'Total amount',
                  prefixText: '₹ ',
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(DateFormat('EEE, d MMM y').format(_date)),
                ),
              ),

              // ---------- Paid by ----------
              _label('PAID BY'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppChip(
                    label: 'You',
                    selected: _paidBy == null,
                    onTap: () => setState(() => _paidBy = null),
                  ),
                  for (final f in friends)
                    AppChip(
                      label: f.name,
                      selected: _paidBy == f.id,
                      onTap: () => setState(() => _paidBy = f.id),
                    ),
                ],
              ),

              // ---------- Split with ----------
              _label('SPLIT BETWEEN'),
              if (_paidBy != null)
                Text(
                  'Between you and ${names[_paidBy] ?? 'your friend'}. '
                  'Coinly tracks only what you and each friend owe each '
                  'other.',
                  style: TextStyle(fontSize: 13, height: 1.4, color: context.muted),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppChip(
                      label: 'You',
                      selected: _includeMe,
                      onTap: () => setState(() => _includeMe = !_includeMe),
                    ),
                    for (final f in friends)
                      AppChip(
                        label: f.name,
                        selected: _picked.contains(f.id),
                        onTap: () => setState(() {
                          if (!_picked.remove(f.id)) _picked.add(f.id);
                        }),
                      ),
                  ],
                ),

              // ---------- How ----------
              _label('HOW TO SPLIT'),
              Wrap(
                spacing: 8,
                children: [
                  AppChip(
                    label: 'Equally',
                    selected: !_exact,
                    onTap: () => setState(() => _exact = false),
                  ),
                  AppChip(
                    label: 'Exact amounts',
                    selected: _exact,
                    onTap: () => setState(() => _exact = true),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: parts.isEmpty
                    ? Text(
                        'Pick who shares this bill.',
                        style: TextStyle(color: context.muted),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < parts.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: avatarColor(
                                      names[parts[i]] ?? '?',
                                    ).withValues(alpha: 0.16),
                                    child: Text(
                                      initialOf(names[parts[i]] ?? '?'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: avatarColor(names[parts[i]] ?? '?'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      names[parts[i]] ?? 'Friend',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (_exact)
                                    SizedBox(
                                      width: 110,
                                      child: TextField(
                                        controller: _ctl(parts[i]),
                                        textAlign: TextAlign.end,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9.]'),
                                          ),
                                        ],
                                        decoration: const InputDecoration(
                                          prefixText: '₹ ',
                                          isDense: true,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      moneyExact.format(cents[i] / 100),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          if (_exact) ...[
                            const Divider(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Assigned ${moneyExact.format(assigned / 100)} '
                                    'of ${moneyExact.format(_totalCents / 100)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.muted,
                                    ),
                                  ),
                                ),
                                Text(
                                  left == 0
                                      ? 'Matches'
                                      : left > 0
                                          ? '${moneyExact.format(left / 100)} left'
                                          : '${moneyExact.format(-left / 100)} over',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: left == 0
                                        ? context.incomeColor
                                        : AppColors.red,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),

              // ---------- Record in my transactions ----------
              if (_paidBy == null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Add to my transactions'),
                  subtitle: const Text(
                    'Records the full amount you paid as an expense, so your '
                    'balance stays correct. Friends\' repayments come back as '
                    'income when you settle up.',
                  ),
                  value: _record,
                  onChanged: (v) => setState(() => _record = v),
                ),
                if (_record) ...[
                  _label('PAY FROM'),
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
                  _label('CATEGORY (OPTIONAL)'),
                  cats.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => Text(
                      'Could not load categories.',
                      style: TextStyle(color: context.muted),
                    ),
                    data: (all) => Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in all.where((c) => c.type == 'expense'))
                          AppChip(
                            icon: iconFromName(c.icon),
                            iconColor: colorFromHex(c.color),
                            label: c.name,
                            selected: _categoryId == c.id,
                            onTap: () => setState(
                              () => _categoryId = _categoryId == c.id ? null : c.id,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],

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
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : () => _save(names),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : const Text('Save split'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}