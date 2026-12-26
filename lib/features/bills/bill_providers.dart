import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase.dart';
import '../accounts/accounts_providers.dart';
import '../transactions/txn_models.dart';
import '../transactions/txn_providers.dart';
import 'bill_models.dart';

/// The signed-in user's id. Everything below refreshes when it changes,
/// so one user never sees another user's cached bills.
final billUserProvider = StreamProvider<String?>((ref) async* {
  final auth = ref.watch(supabaseProvider).auth;
  String? last = auth.currentUser?.id;
  yield last;
  await for (final e in auth.onAuthStateChange) {
    final id = e.session?.user.id;
    if (id != last) {
      last = id;
      yield id;
    }
  }
});

final billsProvider = FutureProvider<List<Bill>>((ref) async {
  await ref.watch(billUserProvider.future);
  final rows = await ref
      .read(supabaseProvider)
      .from('recurring_bills')
      .select('*, categories(name, icon, color), accounts(name)')
      .order('next_due')
      .order('created_at');
  return rows.map(Bill.fromMap).toList();
});

// ---------- Form pickers ----------

class BillCategory {
  const BillCategory(this.id, this.name, this.type, this.icon, this.color);
  final String id;
  final String name;
  final String type; // 'income' | 'expense'
  final String icon;
  final String color;
}

final billCategoriesProvider = FutureProvider<List<BillCategory>>((ref) async {
  await ref.watch(billUserProvider.future);
  final rows = await ref
      .read(supabaseProvider)
      .from('categories')
      .select('id, name, type, icon, color')
      .order('name');
  return [
    for (final r in rows)
      BillCategory(
        r['id'] as String,
        r['name'] as String,
        r['type'] as String,
        (r['icon'] as String?) ?? 'more_horiz',
        (r['color'] as String?) ?? '#78909C',
      ),
  ];
});

class BillAccount {
  const BillAccount(this.id, this.name, this.isDefault);
  final String id;
  final String name;
  final bool isDefault;
}

final billAccountsProvider = FutureProvider<List<BillAccount>>((ref) async {
  await ref.watch(billUserProvider.future);
  ref.watch(accountsProvider); // reload when accounts change
  final rows = await ref
      .read(supabaseProvider)
      .from('accounts')
      .select('id, name, is_default')
      .order('created_at');
  return [
    for (final r in rows)
      BillAccount(
        r['id'] as String,
        r['name'] as String,
        (r['is_default'] as bool?) ?? false,
      ),
  ];
});

// ---------- Repo ----------

final billRepoProvider = Provider<BillRepo>((ref) => BillRepo(ref));

class BillRepo {
  BillRepo(this._ref);
  final Ref _ref;

  SupabaseClient get _db => _ref.read(supabaseProvider);

  void refreshBills() => _ref.invalidate(billsProvider);

  /// A bill that was paid creates a transaction, so refresh money data too.
  void refreshMoney() {
    _ref.invalidate(accountsProvider);
    _ref.invalidate(transactionsProvider);
    _ref.invalidate(monthTxnsProvider);
  }

  Future<void> save({
    Bill? existing,
    required String title,
    required double amount,
    required TxnType type,
    required String categoryId,
    required String accountId,
    required BillFrequency frequency,
    required DateTime nextDue,
    required bool autoPost,
    required int remindDays,
    required bool isActive,
  }) async {
    final data = <String, dynamic>{
      'title': title,
      'amount': amount,
      'type': type.name,
      'category_id': categoryId,
      'account_id': accountId,
      'frequency': frequency.name,
      'auto_post': autoPost,
      'remind_days': remindDays,
      'is_active': isActive,
    };

    if (existing == null) {
      await _db.from('recurring_bills').insert({
        ...data,
        'start_date': sqlDate(nextDue),
        'next_due': sqlDate(nextDue),
      });
    } else {
      // Only restart the schedule if the user changed it. This keeps the
      // month-end anchor (for example the 31st) intact otherwise.
      final scheduleChanged = existing.frequency != frequency ||
          dateOnly(existing.nextDue) != dateOnly(nextDue);

      await _db.from('recurring_bills').update({
        ...data,
        if (scheduleChanged) ...{
          'start_date': sqlDate(nextDue),
          'next_due': sqlDate(nextDue),
          'period_index': 0,
        },
      }).eq('id', existing.id);
    }

    refreshBills();
  }

  Future<void> delete(String id) async {
    await _db.from('recurring_bills').delete().eq('id', id);
    refreshBills();
  }

  /// Pays ([post] = true) or skips one due date. Returns the new due date.
  Future<DateTime> settle({
    required String billId,
    required DateTime due,
    required bool post,
    required DateTime on, // date used for the transaction
    bool refresh = true,
  }) async {
    final res = await _db.rpc('settle_bill', params: {
      'p_bill': billId,
      'p_due': sqlDate(due),
      'p_on': sqlDate(on),
      'p_post': post,
    });
    if (refresh) {
      refreshBills();
      if (post) refreshMoney();
    }
    return parseSqlDate(res as String);
  }
}

// ---------- Auto-add ----------

/// Adds transactions for every "automatic" bill that has come due.
/// Runs once per session (and again after sign-in as another user).
/// Returns how many transactions were added.
final billsAutoPostProvider = FutureProvider<int>((ref) async {
  await ref.watch(billUserProvider.future);
  final repo = ref.read(billRepoProvider);

  final List<Bill> bills;
  try {
    bills = await ref.read(billsProvider.future);
  } catch (_) {
    return 0;
  }

  final today = dateOnly(DateTime.now());
  var posted = 0;

  for (final b in bills.where((b) => b.isActive && b.autoPost)) {
    var due = b.nextDue;
    var guard = 0; // never loop forever (for example a weekly bill after months)
    while (!due.isAfter(today) && guard++ < 120) {
      try {
        due = await repo.settle(
          billId: b.id,
          due: due,
          post: true,
          on: due,
          refresh: false,
        );
        posted++;
      } catch (_) {
        break; // for example already handled on another device
      }
    }
  }

  if (posted > 0) {
    repo.refreshBills();
    repo.refreshMoney();
  }
  return posted;
});