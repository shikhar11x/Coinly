import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase.dart';
import '../../core/user_id.dart';
import '../accounts/accounts_providers.dart';
import '../transactions/txn_providers.dart';
import 'split_models.dart';

final friendBalancesProvider = FutureProvider<List<FriendBalance>>((ref) async {
  await ref.watch(userIdProvider.future);
  final rows = await ref
      .read(supabaseProvider)
      .from('friend_balances')
      .select()
      .order('name');
  return rows.map(FriendBalance.fromMap).toList();
});

/// Every expense and settlement that changes the balance with one friend.
final friendLedgerProvider =
    FutureProvider.family<List<LedgerEntry>, String>((ref, friendId) async {
  await ref.watch(userIdProvider.future);
  final db = ref.read(supabaseProvider);

  // Expenses you paid where this friend has a share.
  final theirShares = await db
      .from('split_shares')
      .select(
        'amount, split_expenses!inner(id, title, expense_date, '
        'paid_by_friend_id, created_at)',
      )
      .eq('friend_id', friendId);

  // Expenses this friend paid (your share of them is what you owe).
  final theyPaid = await db
      .from('split_expenses')
      .select('id, title, expense_date, created_at, split_shares(friend_id, amount)')
      .eq('paid_by_friend_id', friendId);

  final settles = await db
      .from('split_settlements')
      .select('id, amount, direction, settled_on, created_at')
      .eq('friend_id', friendId);

  final out = <LedgerEntry>[];

  for (final r in theirShares) {
    final e = r['split_expenses'] as Map<String, dynamic>;
    if (e['paid_by_friend_id'] != null) continue; // their own share of their bill
    out.add(
      LedgerEntry(
        id: e['id'] as String,
        kind: LedgerKind.expense,
        title: e['title'] as String,
        date: parseDay(e['expense_date'] as String),
        createdAt: DateTime.parse(e['created_at'] as String),
        delta: (r['amount'] as num).toDouble(),
      ),
    );
  }

  for (final e in theyPaid) {
    var mine = 0.0;
    for (final s in (e['split_shares'] as List)) {
      if (s['friend_id'] == null) mine += (s['amount'] as num).toDouble();
    }
    if (mine <= 0) continue;
    out.add(
      LedgerEntry(
        id: e['id'] as String,
        kind: LedgerKind.expense,
        title: e['title'] as String,
        date: parseDay(e['expense_date'] as String),
        createdAt: DateTime.parse(e['created_at'] as String),
        delta: -mine,
      ),
    );
  }

  for (final s in settles) {
    final received = s['direction'] == 'received';
    final amount = (s['amount'] as num).toDouble();
    out.add(
      LedgerEntry(
        id: s['id'] as String,
        kind: received ? LedgerKind.received : LedgerKind.paid,
        title: received ? 'Settled up: they paid you' : 'Settled up: you paid them',
        date: parseDay(s['settled_on'] as String),
        createdAt: DateTime.parse(s['created_at'] as String),
        delta: received ? -amount : amount,
      ),
    );
  }

  out.sort((a, b) {
    final c = b.date.compareTo(a.date);
    return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
  });
  return out;
});

final splitRepoProvider = Provider<SplitRepo>((ref) => SplitRepo(ref));

class SplitRepo {
  SplitRepo(this._ref);
  final Ref _ref;

  dynamic get _db => _ref.read(supabaseProvider);

  void _refresh() {
    _ref.invalidate(friendBalancesProvider);
    _ref.invalidate(friendLedgerProvider);
    // Splits and settle-ups can create transactions.
    _ref.invalidate(accountsProvider);
    _ref.invalidate(transactionsProvider);
    _ref.invalidate(monthTxnsProvider);
  }

  Future<void> addFriend(String name) async {
    await _db.from('friends').insert({'name': name});
    _refresh();
  }

  Future<void> renameFriend(String id, String name) async {
    await _db.from('friends').update({'name': name}).eq('id', id);
    _refresh();
  }

  Future<void> deleteFriend(String id) async {
    await _db.from('friends').delete().eq('id', id);
    _refresh();
  }

  /// [shares]: list of {friend_id: String? (null = you), amount: num}.
  Future<void> addSplit({
    required String title,
    required double total,
    required String? paidBy,
    required DateTime date,
    required String? accountId,
    required String? categoryId,
    required List<Map<String, dynamic>> shares,
  }) async {
    await _db.rpc('add_split', params: {
      'p_title': title,
      'p_total': total,
      'p_paid_by': paidBy,
      'p_date': sqlDate(date),
      'p_account': accountId,
      'p_category': categoryId,
      'p_shares': shares,
    });
    _refresh();
  }

  Future<void> deleteSplit(String expenseId) async {
    await _db.from('split_expenses').delete().eq('id', expenseId);
    _refresh();
  }

  Future<void> settle({
    required String friendId,
    required double amount,
    required bool received,
    required String accountId,
    required DateTime date,
  }) async {
    await _db.rpc('settle_friend', params: {
      'p_friend': friendId,
      'p_amount': amount,
      'p_direction': received ? 'received' : 'paid',
      'p_account': accountId,
      'p_date': sqlDate(date),
    });
    _refresh();
  }

  Future<void> deleteSettlement(String id) async {
    await _db.from('split_settlements').delete().eq('id', id);
    _refresh();
  }
}