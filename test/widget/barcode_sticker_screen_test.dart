import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safishoe_app/features/superadmin/barcode_sticker/data/sticker_design.dart';
import 'package:safishoe_app/features/superadmin/barcode_sticker/presentation/barcode_sticker_screen.dart';

void main() {
  for (final width in [390.0, 1000.0, 1440.0]) {
    testWidgets('designer: no overflow, tick adds and drag moves ($width)',
        (tester) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
          home: BarcodeStickerScreen(initial: StickerDesign())));
      expect(tester.takeException(), isNull);

      expect(find.text('Rs. 2500'), findsNothing);
      await tester.ensureVisible(find.text('Sale Price'));
      await tester.tap(find.descendant(
          of: find.widgetWithText(Row, 'Sale Price').first,
          matching: find.byType(Checkbox)));
      await tester.pump();
      expect(find.text('Rs. 2500'), findsOneWidget);

      final shop = find.byKey(const ValueKey(StickerField.shopName));
      await tester.ensureVisible(shop);
      await tester.pump();
      final before = tester.getTopLeft(shop);
      await tester.drag(shop, const Offset(0, 60));
      await tester.pump();
      expect(tester.getTopLeft(shop).dy, greaterThan(before.dy));
      expect(tester.takeException(), isNull);
    });
  }
}
