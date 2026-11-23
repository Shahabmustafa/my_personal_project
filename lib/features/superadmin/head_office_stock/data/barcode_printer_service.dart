import 'dart:typed_data';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Handles thermal label PDF generation and printing.
/// Call [BarcodePrintService.printLabel] from anywhere in the app.
class BarcodePrintService {
  BarcodePrintService._(); // non-instantiable

  static const String _shopName = 'Safi Shoe';

  // ── Label dimensions (100mm × 50mm sticker) ─────────────────────────
  static const double _labelWidthMm = 100;
  static const double _labelHeightMm = 50;


  /// Same label, but from plain fields — usable with any stock model.
  static Future<void> printLabelFields({
    required String barcode,
    String? sizeName,
    String? colorName,
    String? categoryName,
    String? typeName,
    String? productName,
    double salePrice = 0,
    double discount = 0,
  }) async {
    await Printing.layoutPdf(
      name: 'Barcode_$barcode',
      format: PdfPageFormat(
        _labelWidthMm * PdfPageFormat.mm,
        _labelHeightMm * PdfPageFormat.mm,
      ),
      onLayout: (format) => _buildPdf(
        format,
        barcode: barcode,
        sizeName: sizeName,
        colorName: colorName,
        categoryName: categoryName,
        typeName: typeName,
        productName: productName,
        salePrice: salePrice,
        discount: discount,
      ),
    );
  }

  @visibleForTesting
  static Future<Uint8List> buildPdfForTest(
    PdfPageFormat format, {
    required String barcode,
    String? sizeName,
    String? colorName,
    String? productName,
    double salePrice = 0,
    double discount = 0,
  }) =>
      _buildPdf(format,
          barcode: barcode,
          sizeName: sizeName,
          colorName: colorName,
          productName: productName,
          salePrice: salePrice,
          discount: discount);

  // ── PDF builder ──────────────────────────────────────────────────────
  static Future<Uint8List> _buildPdf(
      PdfPageFormat format, {
    required String barcode,
    String? sizeName,
    String? colorName,
    String? categoryName,
    String? typeName,
    String? productName,
    double salePrice = 0,
    double discount = 0,
  }) async {
    final doc = pw.Document();

    // Use built-in fonts — no network call, works on web + mobile + desktop
    final boldFont = pw.Font.helveticaBold();
    
    doc.addPage(
      pw.Page(
        pageFormat: format,
        // Content upar se shuru hota hai (center nahi) — printer ka feed/offset
        // ho to bhi neeche ke digits sticker ke kinare se kat na jayein.
        margin: const pw.EdgeInsets.fromLTRB(20, 10, 20, 6),
        build: (pw.Context ctx) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.start,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // Shop name
            pw.Text(
              _shopName,
              style: pw.TextStyle(
                font: boldFont,
                fontSize: 13,
                color: PdfColors.black,
              ),
            ),
            pw.SizedBox(height: 3),

            // Article | Size | Color — one line, above barcode
            pw.Text(
              [
                if ((productName ?? '').isNotEmpty) productName!,
                if ((sizeName ?? '').isNotEmpty) sizeName!,
                if ((colorName ?? '').isNotEmpty) colorName!,
              ].join('   '),
              maxLines: 1,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: boldFont, fontSize: 12),
            ),
            pw.SizedBox(height: 3),

            // Code128 barcode bars
            pw.BarcodeWidget(
              barcode: pw.Barcode.code128(),
              data: barcode,
              width: double.infinity,
              height: 36,
              drawText: false,
              color: PdfColors.black,
            ),
            pw.SizedBox(height: 2),

            // Barcode digits
            pw.Text(
              barcode,
              style: pw.TextStyle(
                font: boldFont,
                fontSize: 9,
                letterSpacing: 2.5,
                color: PdfColors.black,
              ),
            ),
          ],
        ),
      ),
    );

    return Uint8List.fromList(await doc.save());
  }
}
