import 'dart:typed_data';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:safishoe_app/features/warehouse/stock_inventory/data/models/warehouse_stock_model.dart';

/// Handles thermal label PDF generation and printing.
/// Call [BarcodePrintService.printLabel] from anywhere in the app.
class BarcodePrintService {
  BarcodePrintService._(); // non-instantiable

  // ── Label dimensions (100mm × 50mm sticker) ─────────────────────────
  static const double _labelWidthMm = 100;
  static const double _labelHeightMm = 50;

  // ── Shop name printed on every label ────────────────────────────────
  static const String _shopName = 'Safi Shoe';

  /// Opens the system print dialog with a thermal-sized PDF label.
  static Future<void> printLabel(WarehouseStockModel stock) => printLabelFields(
        barcode: stock.barcode,
        sizeName: stock.sizeName,
        colorName: stock.colorName,
        categoryName: stock.categoryName,
        typeName: stock.typeName,
        productName: stock.productName,
        salePrice: stock.salePrice,
        discount: stock.discount,
      );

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
    final regularFont = pw.Font.helvetica();
    
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        build: (pw.Context ctx) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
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
            pw.SizedBox(height: 4),

            // Code128 barcode bars
            pw.BarcodeWidget(
              barcode: pw.Barcode.code128(),
              data: barcode,
              width: double.infinity,
              height: 32,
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
            pw.SizedBox(height: 3),

            // Article name
            if ((productName ?? '').isNotEmpty)
              pw.Text(
                productName!,
                maxLines: 1,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: boldFont, fontSize: 12),
              ),
            pw.SizedBox(height: 2),

            // Size | Color
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                _detail('Size', sizeName ?? '—', regularFont, boldFont),
                pw.SizedBox(width: 14),
                _detail('Color', colorName ?? '—', regularFont, boldFont),
              ],
            ),
            pw.SizedBox(height: 3),

            // Price (+ discount)
            if (salePrice > 0) _priceRow(salePrice, discount, boldFont),
          ],
        ),
      ),
    );

    return Uint8List.fromList(await doc.save());
  }

  static String _money(double v) {
    final n = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < n.length; i++) {
      if (i > 0 && (n.length - i) % 3 == 0) b.write(',');
      b.write(n[i]);
    }
    return 'Rs $b';
  }

  static pw.Widget _priceRow(double price, double discount, pw.Font bold) {
    if (discount <= 0) {
      return pw.Text(_money(price),
          style: pw.TextStyle(font: bold, fontSize: 16));
    }
    final net = price * (1 - discount / 100);
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          _money(price),
          style: pw.TextStyle(
            font: bold,
            fontSize: 10,
            color: PdfColors.grey700,
            decoration: pw.TextDecoration.lineThrough,
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          decoration: const pw.BoxDecoration(
            color: PdfColors.black,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
          ),
          child: pw.Text(
            '${discount.toStringAsFixed(discount % 1 == 0 ? 0 : 1)}% OFF',
            style: pw.TextStyle(
                font: bold, fontSize: 9, color: PdfColors.white),
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Text(_money(net), style: pw.TextStyle(font: bold, fontSize: 16)),
      ],
    );
  }

  // ── Label detail row helper ──────────────────────────────────────────
  static pw.Widget _detail(
      String label,
      String value,
      pw.Font regular,
      pw.Font bold,
      ) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          '$label: ',
          style: pw.TextStyle(
            font: regular,
            fontSize: 10,
            color: PdfColors.black,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(font: bold, fontSize: 11),
        ),
      ],
    );
  }
}