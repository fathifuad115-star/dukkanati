import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../domain/models.dart';
import '../domain/reports.dart';
import '../domain/statement.dart';

const _navy = PdfColor.fromInt(0xFF14243A);
const _gold = PdfColor.fromInt(0xFFD6A84B);

/// Arabic: bundled DejaVu Sans (has Arabic glyphs) + `pdf` package RTL shaping.
/// Visual correctness of shaping must be checked on a real PDF (see TEST_REPORT).
Future<pw.Document> _newDoc() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/DejaVuSans.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'),
  );
  return pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
}

pw.Widget _header(String store, String title) => pw.Container(
  padding: const pw.EdgeInsets.only(bottom: 8),
  margin: const pw.EdgeInsets.only(bottom: 10),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _gold, width: 2)),
  ),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        store,
        style: pw.TextStyle(
          fontSize: 16,
          fontWeight: pw.FontWeight.bold,
          color: _navy,
        ),
      ),
      pw.Text(
        title,
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
      ),
    ],
  ),
);

pw.Widget _footer(pw.Context ctx) => pw.Row(
  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
  children: [
    pw.Text(
      'دُكّانتي',
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
    ),
    pw.Text(
      '${ctx.pageNumber} / ${ctx.pagesCount}',
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
    ),
  ],
);

/// Numbers, dates, money and Latin text (no Arabic letters) must be laid out left-to-right,
/// otherwise the bidi algorithm in an RTL cell moves signs and symbols ("-5.00 ₪" -> "5.00- ₪").
bool _noArabic(String s) =>
    s.isNotEmpty && !RegExp(r'[\u0600-\u06FF]').hasMatch(s);

pw.TextDirection _dirOf(String s) =>
    _noArabic(s) ? pw.TextDirection.ltr : pw.TextDirection.rtl;

pw.Widget _row(List<String> cells, {List<int>? flex, bool head = false}) =>
    pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      decoration: pw.BoxDecoration(
        color: head ? _navy : null,
        border: head
            ? null
            : const pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
              ),
      ),
      child: pw.Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            pw.Expanded(
              flex: flex == null ? 1 : flex[i],
              child: pw.Text(
                cells[i],
                textDirection: _dirOf(cells[i]),
                textAlign: _noArabic(cells[i]) ? pw.TextAlign.right : null,
                style: pw.TextStyle(
                  fontSize: 9,
                  color: head ? PdfColors.white : PdfColors.black,
                  fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ),
        ],
      ),
    );

pw.Widget _kv(String k, String v, {bool bold = false}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 2),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        k,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
      pw.Text(
        v,
        textDirection: _dirOf(v),
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    ],
  ),
);

Future<Uint8List> statementPdf(StatementData d, String store) async {
  final doc = await _newDoc();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => _header(store, 'كشف حساب'),
      footer: _footer,
      build: (_) => [
        _kv('الزبون', d.customer.name, bold: true),
        if (d.customer.phone != null) _kv('الهاتف', d.customer.phone!),
        _kv('الفترة', d.period.label),
        _kv('تاريخ الإصدار', formatDate(DateTime.now())),
        pw.SizedBox(height: 8),
        _kv('الرصيد السابق', formatMoney(d.previousBalance), bold: true),
        pw.SizedBox(height: 6),
        _row(
          ['التاريخ', 'البيان', 'مدين', 'دائن', 'الرصيد'],
          flex: [2, 5, 2, 2, 2],
          head: true,
        ),
        for (final l in d.lines)
          _row(
            [
              formatDate(l.date),
              l.description,
              l.debit.isZero ? '' : formatMoney(l.debit),
              l.credit.isZero ? '' : formatMoney(l.credit),
              formatMoney(l.balance),
            ],
            flex: [2, 5, 2, 2, 2],
          ),
        pw.SizedBox(height: 8),
        _kv('إجمالي المدين', formatMoney(d.totalDebits)),
        _kv('إجمالي الدائن', formatMoney(d.totalCredits)),
        _kv('الرصيد الحالي', formatMoney(d.closingBalance), bold: true),
      ],
    ),
  );
  return doc.save();
}

Future<Uint8List> invoicePdf({
  required String store,
  required Customer customer,
  required LedgerTx tx,
  required List<SaleItem> items,
}) async {
  final doc = await _newDoc();
  final total = items.fold<int>(0, (a, i) => a + i.lineTotal.cents);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => _header(store, 'فاتورة بيع'),
      footer: _footer,
      build: (_) => [
        _kv('الزبون', customer.name, bold: true),
        _kv('التاريخ', formatDateTime(tx.occurredAt)),
        // The database has no invoice-number column; the short id is a reference only.
        _kv('المرجع', tx.id.substring(0, 8)),
        pw.SizedBox(height: 8),
        _row(
          ['المنتج', 'الكمية', 'السعر', 'الإجمالي'],
          flex: [5, 2, 2, 2],
          head: true,
        ),
        for (final i in items)
          _row(
            [
              i.productName,
              formatQty(i.quantity),
              formatMoney(i.unitPrice),
              formatMoney(i.lineTotal),
            ],
            flex: [5, 2, 2, 2],
          ),
        pw.SizedBox(height: 8),
        _kv('إجمالي الأصناف', formatMoney(Money(total)), bold: true),
        _kv('إجمالي القيد على الحساب', formatMoney(tx.amount), bold: true),
      ],
    ),
  );
  return doc.save();
}

Future<Uint8List> reportPdf(ReportData r, String store) async {
  final doc = await _newDoc();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => _header(store, r.title),
      footer: _footer,
      build: (_) => [
        for (final s in r.summary) _kv(s.key, s.value),
        pw.SizedBox(height: 8),
        _row(r.headers, head: true),
        for (final row in r.rows) _row(row),
        if (r.rows.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.all(12),
            child: pw.Text('لا توجد بيانات'),
          ),
      ],
    ),
  );
  return doc.save();
}

/// Preview + print (system dialog also offers save/share).
Future<void> previewPdf(Uint8List bytes, String name) =>
    Printing.layoutPdf(onLayout: (_) async => bytes, name: name);

Future<void> sharePdf(Uint8List bytes, String filename) =>
    Printing.sharePdf(bytes: bytes, filename: filename);
