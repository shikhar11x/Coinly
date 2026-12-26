import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase.dart';
import '../../core/user_id.dart';
import 'goal_models.dart';

final goalsProvider = FutureProvider<List<Goal>>((ref) async {
  await ref.watch(userIdProvider.future);
  final rows = await ref
      .read(supabaseProvider)
      .from('goals')
      .select()
      .order('created_at', ascending: false);
  return rows.map(Goal.fromMap).toList();
});

final goalContributionsProvider =
    FutureProvider.family<List<GoalContribution>, String>((ref, goalId) async {
  await ref.watch(userIdProvider.future);
  final rows = await ref
      .read(supabaseProvider)
      .from('goal_contributions')
      .select('id, amount, note, created_at')
      .eq('goal_id', goalId)
      .order('created_at', ascending: false)
      .limit(100);
  return rows.map(GoalContribution.fromMap).toList();
});

final goalRepoProvider = Provider<GoalRepo>((ref) => GoalRepo(ref));

class GoalRepo {
  GoalRepo(this._ref);
  final Ref _ref;

  dynamic get _db => _ref.read(supabaseProvider);

  void _refresh() {
    _ref.invalidate(goalsProvider);
    _ref.invalidate(goalContributionsProvider);
  }

  Future<void> save({
    Goal? existing,
    required String name,
    required double target,
    required DateTime? targetDate,
    required String icon,
    required String color,
  }) async {
    final data = <String, dynamic>{
      'name': name,
      'target_amount': target,
      'target_date': targetDate == null ? null : sqlDate(targetDate),
      'icon': icon,
      'color': color,
    };
    if (existing == null) {
      await _db.from('goals').insert(data);
    } else {
      await _db.from('goals').update(data).eq('id', existing.id);
    }
    _refresh();
  }

  Future<void> delete(String id) async {
    await _db.from('goals').delete().eq('id', id);
    _refresh();
  }

  /// [amount] is positive for a deposit and negative for a withdrawal.
  Future<void> addMoney(String goalId, double amount, String? note) async {
    await _db.from('goal_contributions').insert({
      'goal_id': goalId,
      'amount': amount,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    _refresh();
  }

  Future<void> deleteContribution(String id) async {
    await _db.from('goal_contributions').delete().eq('id', id);
    _refresh();
  }
}