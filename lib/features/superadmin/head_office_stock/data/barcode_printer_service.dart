import 'dart:typed_data';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/service/print/direct_print.dart';
import '../../barcode_sticker/data/sticker_design.dart';

/// Handles thermal label PDF generation and printing.
/// Call [BarcodePrintService.printLabel] from anywhere in the app.
class BarcodePrintService {
  BarcodePrintService._(); // non-instantiable

  /// Same label, but from plain fields — usable with any stock model.
  /// Layout "Barcode Sticker" screen wale saved design se aata hai.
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
    // Design load na ho to bhi printing na ruke — default sticker chhapta hai.
    var design = const StickerDesign();
    try {
      design = await StickerDesignDatasource().fetch();
    } catch (_) {}
    await printDesign(
      design,
      StickerValues(
        barcode: barcode,
        article: productName ?? '',
        size: sizeName ?? '',
        color: colorName ?? '',
        category: categoryName ?? '',
        type: typeName ?? '',
        salePrice: salePrice,
      ),
    );
  }

  /// Diye gaye design se print (designer ka "Test Print" bhi yahi use karta hai).
  static Future<void> printDesign(
      StickerDesign design, StickerValues values) async {
    await printDirectly(
      jobName: 'Barcode_${values.barcode}',
      format: _format(design),
      onLayout: (_) => _buildPdf(design, values),
    );
  }

  static PdfPageFormat _format(StickerDesign d) => PdfPageFormat(
      d.widthMm * PdfPageFormat.mm, d.heightMm * PdfPageFormat.mm);

  @visibleForTesting
  static Future<Uint8List> buildPdfForTest(
          StickerDesign design, StickerValues values) =>
      _buildPdf(design, values);

  // ── PDF builder ──────────────────────────────────────────────────────
  static Future<Uint8List> _buildPdf(
      StickerDesign design, StickerValues values) async {
    final doc = pw.Document();

    // Use built-in fonts — no network call, works on web + mobile + desktop
    final boldFont = pw.Font.helveticaBold();
    final regularFont = pw.Font.helvetica();
    const mm = PdfPageFormat.mm;

    pw.Widget content(StickerField field, StickerElement e) {
      final text = design.textFor(field, values);
      if (field == StickerField.barcode) {
        return pw.BarcodeWidget(
          barcode: pw.Barcode.code128(),
          data: text,
          drawText: false,
          color: PdfColors.black,
        );
      }
      return pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        alignment: switch (e.align) {
          StickerAlign.left => pw.Alignment.centerLeft,
          StickerAlign.center => pw.Alignment.center,
          StickerAlign.right => pw.Alignment.centerRight,
        },
        child: pw.Text(
          text,
          maxLines: 1,
          style: pw.TextStyle(
            font: e.bold ? boldFont : regularFont,
            fontSize: e.fontSize,
            letterSpacing: field == StickerField.barcodeNumber ? 2.5 : 0,
            color: PdfColors.black,
          ),
        ),
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: _format(design),
        margin: pw.EdgeInsets.zero,
        build: (pw.Context ctx) => pw.Stack(
          children: [
            // Stack ko poore sticker ka size dene ke liye.
            pw.SizedBox(
                width: design.widthMm * mm, height: design.heightMm * mm),
            for (final field in StickerField.values)
              if (design.element(field).visible &&
                  design.textFor(field, values).isNotEmpty)
                pw.Positioned(
                  left: design.element(field).x * mm,
                  top: design.element(field).y * mm,
                  child: pw.SizedBox(
                    width: design.element(field).width * mm,
                    height: design.element(field).height * mm,
                    child: content(field, design.element(field)),
                  ),
                ),
          ],
        ),
      ),
    );

    return Uint8List.fromList(await doc.save());
  }
}
