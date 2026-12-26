import 'package:supabase_flutter/supabase_flutter.dart';

import '../transactions/txn_models.dart';

/// Upper limit for one export (keeps the PDF and memory use reasonable).
const kExportMaxRows = 5000;
const _pageSize = 1000; // Supabase returns at most 1000 rows per request

const _select = '*, categories(name, icon, color, type), accounts(name)';

/// All of the signed-in user's transactions in [from, to), newest first.
/// RLS makes sure only this user's rows come back.
Future<({List<Txn> rows, bool truncated})> fetchTransactionsForExport(
  SupabaseClient client, {
  DateTime? from,
  DateTime? to, // exclusive
}) async {
  final out = <Txn>[];

  for (var offset = 0; offset < kExportMaxRows; offset += _pageSize) {
    var q = client.from('transactions').select(_select);
    if (from != null) q = q.gte('date', from.toUtc().toIso8601String());
    if (to != null) q = q.lt('date', to.toUtc().toIso8601String());

    // The second order (id) keeps pages stable when dates are equal.
    final page = await q
        .order('date', ascending: false)
        .order('id', ascending: false)
        .range(offset, offset + _pageSize - 1);

    out.addAll(page.map(Txn.fromMap));
    if (page.length < _pageSize) return (rows: out, truncated: false);
  }

  // Hit the limit: there may be older rows that were left out.
  return (rows: out, truncated: true);
}