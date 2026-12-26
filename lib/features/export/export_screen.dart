import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/supabase.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../transactions/txn_models.dart';
import 'export_builders.dart';
import 'export_repo.dart';

/// Content never gets wider than this (tablets / Chrome).
const double _maxW = 560;

enum _Period {
  thisMonth('This month'),
  lastMonth('Last month'),
  last3Months('Last 3 months'),
  thisYear('This year'),
  financialYear('This FY'),
  all('All time'),
  custom('Custom');

  const _Period(this.label);
  final String label;
}

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  _Period _period = _Period.thisMonth;
  DateTimeRange? _custom;
  TxnType? _type; // null = all

  List<Txn>? _rows; // everything fetched for the period
  bool _loading = true;
  bool _truncated = false;
  String? _error;
  int _req = 0; // ignores answers from outdated requests

  String? _busy; // 'csv' | 'pdf' while a file is being made

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  // ---------- Period -> dates ----------

  ({DateTime? from, DateTime? to, String label, String slug}) get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    DateTime? from;
    DateTime? to; // exclusive

    switch (_period) {
      case _Period.thisMonth:
        from = DateTime(now.year, now.month);
      case _Period.lastMonth:
        from = DateTime(now.year, now.month - 1);
        to = DateTime(now.year, now.month);
      case _Period.last3Months:
        from = DateTime(now.year, now.month - 2);
      case _Period.thisYear:
        from = DateTime(now.year);
      case _Period.financialYear:
        // Indian financial year: 1 April to 31 March
        from = DateTime(now.month >= 4 ? now.year : now.year - 1, 4);
      case _Period.all:
        break;
      case _Period.custom:
        final r = _custom;
        if (r != null) {
          from = DateTime(r.start.year, r.start.month, r.start.day);
          to = DateTime(r.end.year, r.end.month, r.end.day + 1);
        }
    }

    if (from == null) {
      return (from: null, to: null, label: 'All time', slug: 'all-time');
    }

    final endIncl =
        to == null ? today : DateTime(to.year, to.month, to.day - 1);
    final pretty = DateFormat('d MMM y');
    final plain = DateFormat('yyyy-MM-dd');

    return (
      from: from,
      to: to,
      label: '${pretty.format(from)} – ${pretty.format(endIncl)}',
      slug: '${plain.format(from)}_to_${plain.format(endIncl)}',
    );
  }

  // ---------- Loading ----------

  Future<void> _load() async {
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final r = _range;
      final res = await fetchTransactionsForExport(
        ref.read(supabaseProvider),
        from: r.from,
        to: r.to,
      );
      if (!mounted || id != _req) return;
      setState(() {
        _rows = res.rows;
        _truncated = res.truncated;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || id != _req) return;
      setState(() {
        _error = 'Could not load your transactions.';
        _loading = false;
      });
    }
  }

  List<Txn> get _filtered => (_rows ?? const <Txn>[])
      .where((t) => _type == null || t.type == _type)
      .toList();

  void _setPeriod(_Period p) {
    if (p == _Period.custom) {
      _pickCustom();
      return;
    }
    if (p == _period) return;
    setState(() => _period = p);
    _load();
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: _custom,
      helpText: 'Select dates to export',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _custom = picked;
      _period = _Period.custom;
    });
    _load();
  }

  // ---------- Export ----------

  Future<void> _export(BuildContext btnContext, String kind) async {
    if (_busy != null) return;
    final rows = _filtered;
    if (rows.isEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    // iPads need to know where the share sheet should point to.
    final box = btnContext.findRenderObject() as RenderBox?;
    final origin = (box != null && box.hasSize)
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    final range = _range;
    final truncated = _truncated;
    final typeWord = switch (_type) {
      TxnType.income => '-income',
      TxnType.expense => '-expenses',
      null => '',
    };

    HapticFeedback.selectionClick();
    setState(() => _busy = kind);

    try {
      final Uint8List bytes;
      final String name;
      final String mime;

      if (kind == 'csv') {
        bytes = buildCsvBytes(rows);
        name = 'coinly-transactions$typeWord-${range.slug}.csv';
        mime = 'text/csv';
      } else {
        final input = buildReportInput(
          txns: rows,
          period: range.label + (switch (_type) {
            TxnType.income => '  •  Income only',
            TxnType.expense => '  •  Expenses only',
            null => '',
          }),
          truncated: truncated,
        );
        // Built in a separate isolate so the screen does not freeze.
        bytes = await compute(buildReportPdf, input);
        name = 'coinly-report$typeWord-${range.slug}.pdf';
        mime = 'application/pdf';
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: mime)],
          fileNameOverrides: [name],
          subject: 'Coinly export',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Could not create the file: $e')));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  // ---------- Build ----------

  Widget _chip(String label, bool selected, VoidCallback onTap,
      {IconData? icon}) {
    return ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 16),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    final canExport =
        !_loading && _error == null && rows.isNotEmpty && _busy == null;
    final pretty = DateFormat('d MMM y');

    return Scaffold(
      appBar: AppBar(title: const Text('Export data')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
                child: Text(
                  'Keep a backup of your transactions or open them in Excel '
                  'and Google Sheets.',
                  style: TextStyle(fontSize: 13.5, height: 1.4, color: context.muted),
                ),
              ),

              // ---------- Period ----------
              const _Label('PERIOD'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _Period.values)
                    if (p != _Period.custom)
                      _chip(p.label, _period == p, () => _setPeriod(p)),
                  _chip(
                    _period == _Period.custom && _custom != null
                        ? '${pretty.format(_custom!.start)} – '
                            '${pretty.format(_custom!.end)}'
                        : 'Custom',
                    _period == _Period.custom,
                    () => _setPeriod(_Period.custom),
                    icon: Icons.calendar_today_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  'FY is the Indian financial year (1 Apr – 31 Mar).',
                  style: TextStyle(fontSize: 11.5, color: context.muted),
                ),
              ),

              // ---------- Type ----------
              const SizedBox(height: 20),
              const _Label('INCLUDE'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('All', _type == null, () => setState(() => _type = null)),
                  _chip('Income', _type == TxnType.income,
                      () => setState(() => _type = TxnType.income)),
                  _chip('Expenses', _type == TxnType.expense,
                      () => setState(() => _type = TxnType.expense)),
                ],
              ),

              // ---------- Preview ----------
              const SizedBox(height: 22),
              const _Label('PREVIEW'),
              const SizedBox(height: 10),
              _Preview(
                label: _range.label,
                loading: _loading,
                error: _error,
                rows: rows,
                onRetry: _load,
              ),
              if (_truncated && !_loading && _error == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                  child: Text(
                    'Exports are limited to $kExportMaxRows transactions. If '
                    'this period has more, the oldest are left out. Choose a '
                    'shorter period to get them.',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              // ---------- Export buttons ----------
              const SizedBox(height: 22),
              const _Label('EXPORT AS'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (btn) => _ExportTile(
                        icon: Icons.table_chart_outlined,
                        color: AppColors.green,
                        title: 'CSV file',
                        subtitle: 'Excel, Google Sheets',
                        busy: _busy == 'csv',
                        enabled: canExport,
                        onTap: () => _export(btn, 'csv'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Builder(
                      builder: (btn) => _ExportTile(
                        icon: Icons.picture_as_pdf_outlined,
                        color: AppColors.red,
                        title: 'PDF report',
                        subtitle: 'Summary and table',
                        busy: _busy == 'pdf',
                        enabled: canExport,
                        onTap: () => _export(btn, 'pdf'),
                      ),
                    ),
                  ),
                ],
              ),

              // ---------- Info ----------
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cs.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: context.cs.onPrimaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'The file is created on your device and opens in the '
                        'share sheet, so you choose where it goes (Drive, '
                        'Files, email...). On the web it downloads. It '
                        'contains your financial data, so share it only with '
                        'people and apps you trust.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: context.cs.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Pieces
// ============================================================

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: context.muted,
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.label,
    required this.loading,
    required this.error,
    required this.rows,
    required this.onRetry,
  });

  final String label;
  final bool loading;
  final String? error;
  final List<Txn> rows;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const AppCard(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Skeleton(width: 150, height: 13),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Skeleton(height: 40, radius: 12)),
                SizedBox(width: 10),
                Expanded(child: Skeleton(height: 40, radius: 12)),
                SizedBox(width: 10),
                Expanded(child: Skeleton(height: 40, radius: 12)),
              ],
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return AppCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, color: context.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(error!, style: TextStyle(color: context.muted)),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
    }

    if (rows.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            IconBadge(
              icon: Icons.inbox_outlined,
              color: context.muted,
              size: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No transactions', style: context.tt.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    'Nothing found for $label. Try another period.',
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    var income = 0.0;
    var spent = 0.0;
    for (final t in rows) {
      if (t.type == TxnType.income) {
        income += t.amount;
      } else {
        spent += t.amount;
      }
    }

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: 'Transactions',
                  value: '${rows.length}',
                  color: null,
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'Income',
                  value: moneyExact.format(income),
                  color: context.incomeColor,
                ),
              ),
              Expanded(
                child: _Stat(
                  label: 'Spent',
                  value: moneyExact.format(spent),
                  color: AppColors.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: context.muted)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExportTile extends StatelessWidget {
  const _ExportTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: enabled ? onTap : null,
      haptic: false, // _export() already vibrates
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: (enabled || busy) ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cs.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.cs.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              busy
                  ? SizedBox(
                      width: 46,
                      height: 46,
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: color,
                          ),
                        ),
                      ),
                    )
                  : IconBadge(icon: icon, color: color, size: 46),
              const SizedBox(height: 14),
              Text(busy ? 'Preparing…' : title, style: context.tt.titleMedium),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}