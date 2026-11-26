import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Print dialog ke baghair seedha printer par bhejta hai.
///
/// Printer ka intekhab: pehle [printerName] se milta julta printer, warna
/// computer ka default printer. Dialog sirf tab khulta hai jab browser ho,
/// koi asli default printer na mile, ya seedha print fail ho jaye.
Future<void> printDirectly({
  required String jobName,
  required LayoutCallback onLayout,
  String? printerName,
  PdfPageFormat format = PdfPageFormat.standard,
}) async {
  // Browser seedha print ki ijazat nahi deta.
  if (!kIsWeb) {
    try {
      final printer = pickPrinter(await Printing.listPrinters(), printerName);
      if (printer != null) {
        final sent = await Printing.directPrintPdf(
          printer: printer,
          name: jobName,
          format: format,
          onLayout: onLayout,
        );
        if (sent) return;
      }
    } catch (e) {
      debugPrint('Direct print failed, opening dialog: $e');
    }
  }
  await Printing.layoutPdf(name: jobName, format: format, onLayout: onLayout);
}

/// "Microsoft Print to PDF" jaise printer — in par chup chaap bhejne se
/// kaghaz nahi nikalta.
const _virtualPrinters = ['pdf', 'xps', 'onenote', 'fax'];

@visibleForTesting
Printer? pickPrinter(List<Printer> printers, String? name) {
  final needle = name?.trim().toLowerCase() ?? '';
  if (needle.isNotEmpty) {
    for (final p in printers) {
      if (p.name.toLowerCase() == needle) return p;
    }
    for (final p in printers) {
      final n = p.name.toLowerCase();
      if (n.contains(needle) || needle.contains(n)) return p;
    }
  }
  for (final p in printers) {
    final n = p.name.toLowerCase();
    if (p.isDefault && !_virtualPrinters.any(n.contains)) return p;
  }
  return null;
}
