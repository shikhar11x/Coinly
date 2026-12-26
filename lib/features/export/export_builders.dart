import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../transactions/txn_models.dart';

// ============================================================
// CSV
// ============================================================

String _sourceLabel(String m) => switch (m) {
      'receipt_scan' => 'Receipt scan',
      'voice' => 'Voice',
      'sms' => 'SMS',
      _ => 'Manual',
    };

String _two(int n) => n.toString().padLeft(2, '0');

/// Quotes a text cell, and defuses spreadsheet formulas.
String _cell(String s) {
  var v = s;
  // A cell starting with = + - @ can run as a formula in Excel / Sheets.
  if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp(r'[",\r\n]'))) v = '"${v.replaceAll('"', '""')}"';
  return v;
}

/// UTF-8 with a BOM, so Excel shows rupee signs and Hindi correctly.
Uint8List buildCsvBytes(List<Txn> txns) {
  final b = StringBuffer('Date,Time,Type,Amount,Category,Account,Note,Source\r\n');

  for (final t in txns) {
    final d = t.date;
    b.write(
      [
        '${d.year}-${_two(d.month)}-${_two(d.day)}',
        '${_two(d.hour)}:${_two(d.minute)}',
        t.type == TxnType.income ? 'Income' : 'Expense',
        t.amount.toStringAsFixed(2),
        _cell(t.categoryName ?? 'Uncategorized'),
        _cell(t.accountName ?? ''),
        _cell(t.description ?? ''),
        _sourceLabel(t.inputMethod),
      ].join(','),
    );
    b.write('\r\n');
  }

  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(b.toString())]);
}

// ============================================================
// PDF: plain data (all text is formatted before it goes to the isolate)
// ============================================================

class ReportRow {
  const ReportRow({
    required this.date,
    required this.category,
    required this.account,
    required this.note,
    required this.amount,
    required this.isIncome,
  });

  final String date;
  final String category;
  final String account;
  final String note;
  final String amount; // already formatted, with + or -
  final bool isIncome;
}

class ReportCategory {
  const ReportCategory(this.name, this.amount, this.share);
  final String name;
  final String amount;
  final String share;
}

class ReportInput {
  const ReportInput({
    required this.title,
    required this.period,
    required this.generated,
    required this.count,
    required this.income,
    required this.spent,
    required this.net,
    required this.netNegative,
    required this.categories,
    required this.rows,
    required this.truncated,
    required this.hasHiddenNotes,
  });

  final String title;
  final String period;
  final String generated;
  final int count;
  final String income;
  final String spent;
  final String net;
  final bool netNegative;
  final List<ReportCategory> categories;
  final List<ReportRow> rows;
  final bool truncated;
  final bool hasHiddenNotes;
}

/// The PDF's built-in fonts only cover Latin-1, so drop anything else.
String _latin(String s) {
  final out = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x20 && r <= 0x7E) || (r >= 0xA0 && r <= 0xFF)) {
      out.writeCharCode(r);
    }
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Turns transactions into display-ready text. Runs on the main isolate.
ReportInput buildReportInput({
  required List<Txn> txns,
  required String period,
  required bool truncated,
}) {
  final money = NumberFormat.decimalPatternDigits(
    locale: 'en_IN',
    decimalDigits: 2,
  );
  String rs(double v) => 'Rs ${money.format(v)}';
  final dateFmt = DateFormat('dd MMM y');

  var income = 0.0;
  var spent = 0.0;
  var hidden = false;
  final byCat = <String, double>{};
  final rows = <ReportRow>[];

  for (final t in txns) {
    final isIncome = t.type == TxnType.income;

    var category = _latin(t.categoryName ?? 'Uncategorized');
    if (category.isEmpty) category = 'Category';

    if (isIncome) {
      income += t.amount;
    } else {
      spent += t.amount;
      byCat[category] = (byCat[category] ?? 0) + t.amount;
    }

    final rawNote = (t.description ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    var note = _latin(rawNote);
    if (rawNote.isNotEmpty && note != rawNote) hidden = true;
    if (rawNote.isNotEmpty && note.isEmpty) note = '(see CSV)';

    rows.add(
      ReportRow(
        date: dateFmt.format(t.date),
        category: category,
        account: _latin(t.accountName ?? ''),
        note: note,
        amount: '${isIncome ? '+' : '-'}${rs(t.amount)}',
        isIncome: isIncome,
      ),
    );
  }

  final sorted = byCat.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final categories = [
    for (final e in sorted.take(10))
      ReportCategory(
        e.key,
        rs(e.value),
        '${(e.value / spent * 100).toStringAsFixed(1)}%',
      ),
  ];

  final net = income - spent;

  return ReportInput(
    title: 'Coinly transaction report',
    period: period,
    generated: DateFormat('d MMM y, h:mm a').format(DateTime.now()),
    count: txns.length,
    income: rs(income),
    spent: rs(spent),
    net: net < 0 ? '-${rs(-net)}' : rs(net),
    netNegative: net < 0,
    categories: categories,
    rows: rows,
    truncated: truncated,
    hasHiddenNotes: hidden,
  );
}

// ============================================================
// PDF layout (top-level so it can run in a separate isolate)
// ============================================================

Future<Uint8List> buildReportPdf(ReportInput r) async {
  const green = PdfColor.fromInt(0xFF20B875);
  const red = PdfColor.fromInt(0xFFE53935);
  const ink = PdfColor.fromInt(0xFF17201C);
  const muted = PdfColor.fromInt(0xFF6D7873);
  const line = PdfColor.fromInt(0xFFE4E9EC);
  const soft = PdfColor.fromInt(0xFFF5F7F8);
  const dark = PdfColor.fromInt(0xFF111715);

  final doc = pw.Document(title: r.title, author: 'Coinly');
  final theme = pw.ThemeData.withFont(
    base: pw.Font.helvetica(),
    bold: pw.Font.helveticaBold(),
  );

  pw.TextStyle t(double size, {PdfColor color = ink, bool bold = false}) =>
      pw.TextStyle(
        fontSize: size,
        color: color,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );

  pw.Widget cell(
    String text, {
    pw.TextStyle? style,
    pw.Alignment align = pw.Alignment.centerLeft,
    double v = 5,
  }) =>
      pw.Container(
        alignment: align,
        padding: pw.EdgeInsets.symmetric(horizontal: 6, vertical: v),
        child: pw.Text(text, style: style ?? t(9)),
      );

  pw.Widget box(String label, String value, PdfColor color) => pw.Expanded(
        child: pw.Container(
          padding: pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: soft,
            border: pw.Border.all(color: line),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label, style: t(9, color: muted)),
              pw.SizedBox(height: 4),
              pw.Text(value, style: t(14, color: color, bold: true)),
            ],
          ),
        ),
      );

  pw.Widget heading(String text) => pw.Padding(
        padding: pw.EdgeInsets.only(top: 18, bottom: 8),
        child: pw.Text(text, style: t(12, bold: true)),
      );

  final rowBorder = pw.TableBorder(
    horizontalInside: pw.BorderSide(color: line, width: 0.5),
  );

  // ---------- Category table ----------
  final catTable = pw.Table(
    columnWidths: {
      0: pw.FlexColumnWidth(3),
      1: pw.FixedColumnWidth(100),
      2: pw.FixedColumnWidth(48),
    },
    border: rowBorder,
    children: [
      for (final c in r.categories)
        pw.TableRow(
          children: [
            cell(c.name),
            cell(c.amount, align: pw.Alignment.centerRight),
            cell(
              c.share,
              style: t(9, color: muted),
              align: pw.Alignment.centerRight,
            ),
          ],
        ),
    ],
  );

  // ---------- Transactions table ----------
  final headStyle = t(9, color: PdfColors.white, bold: true);
  final txRows = <pw.TableRow>[
    pw.TableRow(
      repeat: true, // header is repeated on every page
      decoration: pw.BoxDecoration(color: dark),
      children: [
        cell('Date', style: headStyle, v: 6),
        cell('Category', style: headStyle, v: 6),
        cell('Note', style: headStyle, v: 6),
        cell('Account', style: headStyle, v: 6),
        cell('Amount', style: headStyle, align: pw.Alignment.centerRight, v: 6),
      ],
    ),
  ];
  for (var i = 0; i < r.rows.length; i++) {
    final row = r.rows[i];
    txRows.add(
      pw.TableRow(
        decoration: i.isOdd ? pw.BoxDecoration(color: soft) : null,
        children: [
          cell(row.date),
          cell(row.category),
          cell(row.note),
          cell(row.account),
          cell(
            row.amount,
            style: t(9, color: row.isIncome ? green : red, bold: true),
            align: pw.Alignment.centerRight,
          ),
        ],
      ),
    );
  }
  final txTable = pw.Table(
    columnWidths: {
      0: pw.FixedColumnWidth(62),
      1: pw.FlexColumnWidth(2),
      2: pw.FlexColumnWidth(3),
      3: pw.FlexColumnWidth(2),
      4: pw.FixedColumnWidth(92),
    },
    border: rowBorder,
    children: txRows,
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.fromLTRB(32, 36, 32, 40),
      theme: theme,
      maxPages: 500, // the default (20) is too low for big exports
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              margin: pw.EdgeInsets.only(bottom: 10),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Coinly', style: t(10, color: green, bold: true)),
                  pw.Text(r.period, style: t(9, color: muted)),
                ],
              ),
            ),
      footer: (ctx) => pw.Container(
        margin: pw.EdgeInsets.only(top: 12),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Generated by Coinly on ${r.generated}',
              style: t(8, color: muted),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: t(8, color: muted),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text('Coinly', style: t(22, color: green, bold: true)),
            pw.Text('Transaction report', style: t(13, color: muted)),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Divider(color: line, thickness: 1),
        pw.SizedBox(height: 4),
        pw.Text(r.period, style: t(12, bold: true)),
        pw.SizedBox(height: 2),
        pw.Text(
          '${r.count} ${r.count == 1 ? 'transaction' : 'transactions'}',
          style: t(10, color: muted),
        ),
        pw.SizedBox(height: 14),
        pw.Row(
          children: [
            box('Income', r.income, green),
            pw.SizedBox(width: 10),
            box('Spent', r.spent, red),
            pw.SizedBox(width: 10),
            box('Net', r.net, r.netNegative ? red : green),
          ],
        ),
        if (r.categories.isNotEmpty) ...[
          heading('Spending by category'),
          catTable,
        ],
        heading('Transactions'),
        txTable,
        if (r.truncated)
          pw.Padding(
            padding: pw.EdgeInsets.only(top: 10),
            child: pw.Text(
              'This report is limited to the latest ${r.rows.length} '
              'transactions. Older ones in this period are not included.',
              style: t(9, color: muted),
            ),
          ),
        if (r.hasHiddenNotes)
          pw.Padding(
            padding: pw.EdgeInsets.only(top: 6),
            child: pw.Text(
              'Notes written in other scripts (for example Hindi) cannot be '
              'shown in this PDF. They are included in the CSV export.',
              style: t(9, color: muted),
            ),
          ),
      ],
    ),
  );

  return doc.save();
}