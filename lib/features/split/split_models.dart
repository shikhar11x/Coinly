import 'package:material_ui/material_ui.dart';

import '../bills/bill_models.dart' show parseSqlDate;

export '../bills/bill_models.dart' show dateOnly, sqlDate;

/// A friend plus the running balance with them.
/// balance > 0: they owe you. balance < 0: you owe them.
class FriendBalance {
  const FriendBalance({
    required this.id,
    required this.name,
    required this.balance,
  });

  final String id;
  final String name;
  final double balance;

  factory FriendBalance.fromMap(Map<String, dynamic> m) => FriendBalance(
        id: m['friend_id'] as String,
        name: m['name'] as String,
        balance: (m['balance'] as num).toDouble(),
      );

  bool get settled => balance.abs() < 0.005;
  bool get owesYou => balance >= 0.005;
  bool get youOwe => balance <= -0.005;
}

enum LedgerKind { expense, received, paid }

/// One line in the history with a friend.
/// delta > 0 means they owe you more. delta < 0 means they owe you less.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.date,
    required this.createdAt,
    required this.delta,
  });

  final String id;
  final LedgerKind kind;
  final String title;
  final DateTime date;
  final DateTime createdAt;
  final double delta;

  bool get isSettlement => kind != LedgerKind.expense;
}

// ---------- Money maths in whole paise ----------

int toCents(double v) => (v * 100).round();

/// Splits [total] paise into [n] parts that add up exactly.
List<int> equalCents(int total, int n) {
  if (n <= 0) return const [];
  final base = total ~/ n;
  final rem = total % n;
  return [for (var i = 0; i < n; i++) base + (i < rem ? 1 : 0)];
}

double? parseAmount(String s) => double.tryParse(s.replaceAll(',', '').trim());

String plainAmount(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

// ---------- Avatars ----------

const _palette = [
  Color(0xFF20B875),
  Color(0xFF42A5F5),
  Color(0xFFAB47BC),
  Color(0xFFFFA726),
  Color(0xFFEF5350),
  Color(0xFF26A69A),
  Color(0xFFEC407A),
  Color(0xFF8D6E63),
];

Color avatarColor(String name) {
  var sum = 0;
  for (final c in name.toLowerCase().codeUnits) {
    sum += c;
  }
  return _palette[sum % _palette.length];
}

String initialOf(String name) =>
    name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

DateTime parseDay(String s) => parseSqlDate(s);