import 'package:material_ui/material_ui.dart';

import '../bills/bill_models.dart' show parseSqlDate;

export '../bills/bill_models.dart' show dateOnly, sqlDate;

const goalIcons = <String, IconData>{
  'savings': Icons.savings_rounded,
  'travel': Icons.flight_takeoff_rounded,
  'phone': Icons.smartphone_rounded,
  'laptop': Icons.laptop_mac_rounded,
  'home': Icons.home_rounded,
  'car': Icons.directions_car_rounded,
  'bike': Icons.two_wheeler_rounded,
  'study': Icons.school_rounded,
  'wedding': Icons.favorite_rounded,
  'holiday': Icons.beach_access_rounded,
  'emergency': Icons.shield_rounded,
  'party': Icons.celebration_rounded,
};

IconData goalIcon(String key) => goalIcons[key] ?? Icons.savings_rounded;

const goalColors = [
  '#20B875',
  '#42A5F5',
  '#AB47BC',
  '#FFA726',
  '#EF5350',
  '#26A69A',
  '#EC407A',
  '#8D6E63',
];

class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
    required this.targetDate,
    required this.icon,
    required this.color,
  });

  final String id;
  final String name;
  final double target;
  final double saved;
  final DateTime? targetDate; // date only
  final String icon;
  final String color;

  factory Goal.fromMap(Map<String, dynamic> m) {
    final td = m['target_date'] as String?;
    return Goal(
      id: m['id'] as String,
      name: m['name'] as String,
      target: (m['target_amount'] as num).toDouble(),
      saved: (m['saved_amount'] as num).toDouble(),
      targetDate: td == null ? null : parseSqlDate(td),
      icon: (m['icon'] as String?) ?? 'savings',
      color: (m['color'] as String?) ?? '#20B875',
    );
  }

  double get progress =>
      target <= 0 ? 0 : (saved / target).clamp(0.0, 1.0).toDouble();

  double get remaining => target > saved ? target - saved : 0;

  bool get isDone => saved >= target;

  /// Whole days until the deadline (negative = passed). Null without a deadline.
  int? daysLeft(DateTime today) {
    final d = targetDate;
    if (d == null) return null;
    return DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
  }

  /// How much to save each month to reach the goal on time.
  double? suggestedMonthly(DateTime today) {
    final days = daysLeft(today);
    if (isDone || days == null) return null;
    if (days <= 0) return remaining;
    final months = (days / 30.4375).ceil().clamp(1, 1200);
    return remaining / months;
  }
}

class GoalContribution {
  const GoalContribution({
    required this.id,
    required this.amount,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final double amount; // negative = withdrawal
  final String? note;
  final DateTime createdAt;

  bool get isWithdrawal => amount < 0;

  factory GoalContribution.fromMap(Map<String, dynamic> m) => GoalContribution(
        id: m['id'] as String,
        amount: (m['amount'] as num).toDouble(),
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      );
}

double? parseAmount(String s) => double.tryParse(s.replaceAll(',', '').trim());

String plainAmount(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);