import 'package:flutter_test/flutter_test.dart';
import 'package:safishoe_app/features/superadmin/barcode_sticker/data/sticker_design.dart';
import 'package:safishoe_app/features/superadmin/head_office_stock/data/barcode_printer_service.dart';

void main() {
  test('design json round trip keeps positions and visibility', () {
    const base = StickerDesign();
    final changed = base.withElement(
        StickerField.price,
        base.element(StickerField.price).copyWith(
            visible: true, x: 12, align: StickerAlign.left));
    final back = StickerDesign.fromJson(changed.toJson());
    expect(back.toJson(), changed.toJson());
  });

  test('clamp keeps an element inside the sticker', () {
    const d = StickerDesign(widthMm: 50, heightMm: 25);
    final e = d.clamp(d.element(StickerField.barcode).copyWith(x: 999, y: -5));
    expect(e.x + e.width, lessThanOrEqualTo(50));
    expect(e.y, 0);
  });

  test('pdf builds with every item visible', () async {
    var d = const StickerDesign();
    for (final f in StickerField.values) {
      d = d.withElement(f, d.element(f).copyWith(visible: true));
    }
    final bytes =
        await BarcodePrintService.buildPdfForTest(d, StickerValues.sample);
    expect(bytes, isNotEmpty);
  });
}
