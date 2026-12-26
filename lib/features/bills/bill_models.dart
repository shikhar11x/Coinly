import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../transactions/txn_models.dart';

enum BillFrequency {
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly');

  const BillFrequency(this.label);
  final String label;
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String sqlDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseSqlDate(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

class Bill {
  const Bill({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColor,
    required this.accountId,
    required this.accountName,
    required this.frequency,
    required this.nextDue,
    required this.autoPost,
    required this.remindDays,
    required this.isActive,
  });

  final String id;
  final String title;
  final double amount;
  final TxnType type;
  final String? categoryId;
  final String categoryName;
  final String categoryIcon;
  final String categoryColor;
  final String accountId;
  final String accountName;
  final BillFrequency frequency;
  final DateTime nextDue; // date only
  final bool autoPost;
  final int remindDays;
  final bool isActive;

  bool get isIncome => type == TxnType.income;

  factory Bill.fromMap(Map<String, dynamic> m) {
    final cat = m['categories'] as Map<String, dynamic>?;
    final acc = m['accounts'] as Map<String, dynamic>?;
    return Bill(
      id: m['id'] as String,
      title: m['title'] as String,
      amount: (m['amount'] as num).toDouble(),
      type: TxnType.values.byName(m['type'] as String),
      categoryId: m['category_id'] as String?,
      categoryName: (cat?['name'] as String?) ?? 'Uncategorized',
      categoryIcon: (cat?['icon'] as String?) ?? 'more_horiz',
      categoryColor: (cat?['color'] as String?) ?? '#78909C',
      accountId: m['account_id'] as String,
      accountName: (acc?['name'] as String?) ?? '',
      frequency: BillFrequency.values.byName(m['frequency'] as String),
      nextDue: parseSqlDate(m['next_due'] as String),
      autoPost: m['auto_post'] as bool,
      remindDays: m['remind_days'] as int,
      isActive: m['is_active'] as bool,
    );
  }

  /// Whole days from [today] to the due date (negative = overdue).
  int daysUntil(DateTime today) => DateTime.utc(
        nextDue.year,
        nextDue.month,
        nextDue.day,
      ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

  /// What this bill costs per month on average.
  double get monthlyAmount => switch (frequency) {
        BillFrequency.weekly => amount * 52 / 12,
        BillFrequency.monthly => amount,
        BillFrequency.yearly => amount / 12,
      };
}

class BillStatus {
  const BillStatus(this.text, this.color, this.isDue);
  final String text;
  final Color color;
  final bool isDue; // due today or overdue
}

BillStatus billStatus(Bill b, DateTime today, Color muted) {
  final d = b.daysUntil(today);
  if (d < 0) {
    return BillStatus(
      'Overdue by ${-d} ${-d == 1 ? 'day' : 'days'}',
      AppColors.red,
      true,
    );
  }
  if (d == 0) return const BillStatus('Due today', AppColors.orange, true);
  if (d == 1) return const BillStatus('Tomorrow', AppColors.orange, false);
  if (d <= 7) return BillStatus('In $d days', AppColors.orange, false);
  return BillStatus('In $d days', muted, false);
}