import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';


/// Ek printed stock-report ki line.
class StockReportRow {
  final String barcode;
  final String? branch;
  final String? article, brand, size, color, category, type;
  final int quantity;
  final double salePrice;
  const StockReportRow({
    required this.barcode,
    this.branch,
    this.article,
    this.brand,
    this.size,
    this.color,
    this.category,
    this.type,
    required this.quantity,
    required this.salePrice,
  });
}

/// Same article (article, color, brand, category, type) with all its sizes
/// rolled into one printed line.
class _PrintGroup {
  final List<StockReportRow> items;
  _PrintGroup(this.items);

  StockReportRow get first => items.first;
  int get qty => items.fold(0, (a, r) => a + r.quantity);

  String get barcode =>
      items.length == 1 ? first.barcode : '${items.length} barcodes';

  /// "7 (3), 8 (5), 9 (2)" — size with its pairs, smallest size first.
  String get sizes {
    final sorted = [...items]
      ..sort((a, b) {
        final x = double.tryParse(a.size ?? '');
        final y = double.tryParse(b.size ?? '');
        if (x != null && y != null) return x.compareTo(y);
        return (a.size ?? '').compareTo(b.size ?? '');
      });
    return sorted.map((r) => '${r.size ?? '-'} (${r.quantity})').join(', ');
  }

  String get price {
    final prices = items.map((r) => r.salePrice);
    final lo = prices.reduce((a, b) => a < b ? a : b);
    final hi = prices.reduce((a, b) => a > b ? a : b);
    return lo == hi
        ? lo.toStringAsFixed(0)
        : '${lo.toStringAsFixed(0)} - ${hi.toStringAsFixed(0)}';
  }
}

List<_PrintGroup> _groupRows(List<StockReportRow> rows) {
  final map = <String, List<StockReportRow>>{};
  for (final r in rows) {
    final key = [r.branch, r.article, r.color, r.brand, r.category, r.type].join('|');
    map.putIfAbsent(key, () => []).add(r);
  }
  return [for (final items in map.values) _PrintGroup(items)];
}

pw.Widget _groupBlock(int no, _PrintGroup g, pw.Font bold, bool showBranch) {
  final sorted = [...g.items]
    ..sort((a, b) {
      final x = double.tryParse(a.size ?? '');
      final y = double.tryParse(b.size ?? '');
      if (x != null && y != null) return x.compareTo(y);
      return (a.size ?? '').compareTo(b.size ?? '');
    });
  final f = g.first;
  final info = [
    if (showBranch && f.branch != null) f.branch!,
    f.color ?? '-',
    f.category ?? '-',
    if (f.type != null) f.type!,
  ].join(' | ');
  const grey = PdfColor.fromInt(0xFF666666);
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(width: 0.4, color: grey)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text('$no. ${f.article ?? '-'}',
                  style: pw.TextStyle(font: bold, fontSize: 10)),
            ),
            pw.Text('Rs.${g.price}',
                style: pw.TextStyle(font: bold, fontSize: 10)),
          ],
        ),
        pw.Text(info, style: const pw.TextStyle(fontSize: 8)),
        pw.SizedBox(height: 2),
        for (final r in sorted)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 1.5),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Size:${r.size ?? '-'}',
                    style: pw.TextStyle(font: bold, fontSize: 9)),
                pw.Text(r.barcode,
                    style: const pw.TextStyle(fontSize: 7, color: grey)),
                pw.Text('Qty: ${r.quantity}',
                    style: pw.TextStyle(font: bold, fontSize: 9)),
              ],
            ),
          ),
      ],
    ),
  );
}

/// 80mm thermal stock report (current filters ke rows) — browser/OS print dialog kholta hai.
class StockReportPrinter {
  StockReportPrinter._();

  static Future<void> print({
    required List<StockReportRow> rows,
    String title = 'Stock Inventory',
    required List<String> filterLabels,
    bool showBrand = true,
    bool showBranch = false,
  }) async {
    final bold = pw.Font.helveticaBold();
    final regular = pw.Font.helvetica();
    final totalQty = rows.fold<int>(0, (a, r) => a + r.quantity);
    final totalValue =
        rows.fold<double>(0, (a, r) => a + r.quantity * r.salePrice);
    final groups = _groupRows(rows);
    final now = DateTime.now();
    final stamp = '${now.day.toString().padLeft(2, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-${now.year}';

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      // 80mm thermal roll — printable area paper se chhota, is liye right
      // margin zyada (print_service ke receipts jaisa).
      pageFormat: const PdfPageFormat(
        80 * PdfPageFormat.mm,
        297 * PdfPageFormat.mm,
        marginLeft: 4 * PdfPageFormat.mm,
        marginRight: 9 * PdfPageFormat.mm,
        marginTop: 5 * PdfPageFormat.mm,
        marginBottom: 5 * PdfPageFormat.mm,
      ),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      header: (c) => c.pageNumber > 1
          ? pw.SizedBox()
          : pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(title,
                      style: pw.TextStyle(font: bold, fontSize: 12)),
                ),
                pw.Center(
                  child: pw.Text(stamp,
                      style: const pw.TextStyle(fontSize: 8)),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  filterLabels.isEmpty
                      ? 'Filters: All stock'
                      : 'Filters: ${filterLabels.join(' | ')}',
                  style: const pw.TextStyle(fontSize: 7),
                ),
                pw.SizedBox(height: 4),
              ],
            ),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Page ${c.pageNumber} / ${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 6)),
      ),
      build: (_) => [
        for (var i = 0; i < groups.length; i++) _groupBlock(i + 1, groups[i], bold, showBranch),
        pw.SizedBox(height: 6),
        pw.Text('Articles: ${groups.length}',
            style: pw.TextStyle(font: bold, fontSize: 8)),
        pw.Text('Total Pairs: $totalQty',
            style: pw.TextStyle(font: bold, fontSize: 8)),
        pw.Text('Total Sale Price: Rs. ${totalValue.round()}',
            style: pw.TextStyle(font: bold, fontSize: 8)),
      ],
    ));

    await Printing.layoutPdf(
      name: '$title $stamp',
      onLayout: (_) => doc.save(),
    );
  }
}
