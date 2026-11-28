import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:barcode/barcode.dart' show BarcodeBar;
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';

import '../../head_office_stock/data/barcode_printer_service.dart';
import '../data/sticker_design.dart';

/// Barcode sticker designer — kya print ho (checkbox) aur kahan (drag).
class BarcodeStickerScreen extends StatefulWidget {
  /// Tests ke liye — diya ho to database se load nahi hota.
  final StickerDesign? initial;

  const BarcodeStickerScreen({super.key, this.initial});

  @override
  State<BarcodeStickerScreen> createState() => _BarcodeStickerScreenState();
}

class _BarcodeStickerScreenState extends State<BarcodeStickerScreen> {
  final _datasource = StickerDesignDatasource();
  StickerDesign? _design;
  StickerField _selected = StickerField.shopName;
  String? _error;
  bool _saving = false;

  /// Reset par barhta hai taake text fields nayi values dikhayein.
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _design = widget.initial;
    if (_design == null) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final design = await _datasource.fetch();
      if (mounted) setState(() => _design = design);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _datasource.save(_design!);
      if (mounted) _message('Sticker design saved');
    } catch (e) {
      if (mounted) _message(friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _update(StickerField field, StickerElement element) => setState(() =>
      _design = _design!.withElement(field, _design!.clamp(element)));

  static const _blue = AppColors.lightPrimary;
  static const _ink = Color(0xFF1F2333);
  static const _muted = Color(0xFF8A8FA3);
  static const _line = Color(0xFFE6E8F0);
  static const _tint = Color(0xFFEDF1FD);

  static const _icons = {
    StickerField.shopName: Icons.storefront_outlined,
    StickerField.article: Icons.sell_outlined,
    StickerField.size: Icons.straighten,
    StickerField.color: Icons.palette_outlined,
    StickerField.category: Icons.category_outlined,
    StickerField.type: Icons.style_outlined,
    StickerField.price: Icons.payments_outlined,
    StickerField.barcode: Icons.view_week_outlined,
    StickerField.barcodeNumber: Icons.pin_outlined,
    StickerField.customText: Icons.text_fields,
  };

  /// Sliders, chips aur buttons app ke neele rang mein.
  ThemeData _theme(BuildContext context) {
    final base = Theme.of(context);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 14);
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: _blue,
        secondaryContainer: _tint,
        onSecondaryContainer: _blue,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            shape: shape,
            padding: padding),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            foregroundColor: _ink,
            backgroundColor: Colors.white,
            side: const BorderSide(color: _line),
            shape: shape,
            padding: padding),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = _design;
    return Theme(
      data: _theme(context),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FC),
        body: _error != null
            ? ErrorView(error: _error, onRetry: _load)
            : design == null
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(builder: (context, box) {
                    final preview = _previewCard(design, box.maxHeight);
                    final properties = _propertiesCard(design);
                    // Chori screen: header aur preview jagah par rehte hain,
                    // dono column apne andar scroll hote hain.
                    if (box.maxWidth >= 900) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _header(),
                            const SizedBox(height: 16),
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    width: 280,
                                    child: SingleChildScrollView(
                                      padding:
                                          const EdgeInsets.only(bottom: 20),
                                      child: _sidePanel(design),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      padding:
                                          const EdgeInsets.only(bottom: 20),
                                      child: Column(
                                        children: [
                                          preview,
                                          const SizedBox(height: 12),
                                          properties,
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _header(),
                        const SizedBox(height: 16),
                        preview,
                        const SizedBox(height: 12),
                        properties,
                        const SizedBox(height: 12),
                        _sidePanel(design),
                      ],
                    );
                  }),
      ),
    );
  }

  Widget _header() => Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Barcode Sticker',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: _ink)),
              Text('Choose what to print and drag it into place',
                  style: TextStyle(fontSize: 13, color: _muted)),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() {
                  _design = const StickerDesign();
                  _version++;
                }),
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Reset'),
              ),
              OutlinedButton.icon(
                onPressed: () => BarcodePrintService.printDesign(
                    _design!, StickerValues.sample),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Test Print'),
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check, size: 18),
                label: Text(_saving ? 'Saving...' : 'Save Design'),
              ),
            ],
          ),
        ],
      );

  Widget _card({required String title, Widget? trailing, required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _ink)),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );

  // ── Left panel: kya print ho, phir sticker size aur texts ──────────────
  Widget _sidePanel(StickerDesign design) => Column(
        children: [
          _card(
            title: 'Show on sticker',
            trailing: Text(
              '${StickerField.values.where((f) => design.element(f).visible).length}'
              ' / ${StickerField.values.length}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            child: Column(
              children: [
                for (final f in StickerField.values) _fieldRow(design, f),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            title: 'Sticker size & text',
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _numberField('Width (mm)', design.widthMm, 20, 200,
                          (v) => _resize(widthMm: v)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _numberField('Height (mm)', design.heightMm, 15,
                          200, (v) => _resize(heightMm: v)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _textField(
                    'Shop name',
                    design.shopName,
                    (v) => setState(
                        () => _design = _design!.copyWith(shopName: v))),
                const SizedBox(height: 12),
                _textField(
                    'Custom text',
                    design.customText,
                    (v) => setState(
                        () => _design = _design!.copyWith(customText: v))),
              ],
            ),
          ),
        ],
      );

  Widget _fieldRow(StickerDesign design, StickerField f) {
    final selected = f == _selected;
    final visible = design.element(f).visible;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? _tint : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _selected = f),
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                Icon(_icons[f],
                    size: 18,
                    color: selected
                        ? _blue
                        : visible
                            ? _ink
                            : _muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    f.label,
                    style: TextStyle(
                      fontSize: 13,
                      color: selected
                          ? _blue
                          : visible
                              ? _ink
                              : _muted,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
                Checkbox(
                  visualDensity: VisualDensity.compact,
                  value: visible,
                  onChanged: (v) {
                    _selected = f;
                    _update(f, design.element(f).copyWith(visible: v));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Sticker chhota ho to sab elements andar hi rahein.
  void _resize({double? widthMm, double? heightMm}) {
    var next = _design!.copyWith(widthMm: widthMm, heightMm: heightMm);
    for (final f in StickerField.values) {
      next = next.withElement(f, next.clamp(next.element(f)));
    }
    setState(() => _design = next);
  }

  // ── Preview canvas ─────────────────────────────────────────────────────
  Widget _previewCard(StickerDesign design, double screenHeight) => _card(
        title: 'Live preview',
        trailing: Text(
          '${design.widthMm.toStringAsFixed(0)} × '
          '${design.heightMm.toStringAsFixed(0)} mm',
          style: const TextStyle(fontSize: 12, color: _muted),
        ),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF0F6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: _canvas(
              design, (screenHeight * 0.42).clamp(180.0, 420.0).toDouble()),
        ),
      );

  Widget _canvas(StickerDesign design, double maxHeight) => LayoutBuilder(
        builder: (context, box) {
          // Pixels per mm — width aur height dono mein fit.
          final byWidth = box.maxWidth / design.widthMm;
          final byHeight = maxHeight / design.heightMm;
          final scale =
              (byWidth < byHeight ? byWidth : byHeight).clamp(1.0, 8.0);
          return Center(
            child: Container(
              width: design.widthMm * scale,
              height: design.heightMm * scale,
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 14,
                      offset: Offset(0, 4)),
                ],
              ),
              child: Stack(
                children: [
                  for (final f in StickerField.values)
                    if (design.element(f).visible) _item(design, f, scale),
                ],
              ),
            ),
          );
        },
      );

  Widget _item(StickerDesign design, StickerField field, double scale) {
    final e = design.element(field);
    return Positioned(
      key: ValueKey(field),
      left: e.x * scale,
      top: e.y * scale,
      width: e.width * scale,
      height: e.height * scale,
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _ItemDragRecognizer:
                GestureRecognizerFactoryWithHandlers<_ItemDragRecognizer>(
              _ItemDragRecognizer.new,
              (r) => r
                ..onDown = ((_) => setState(() => _selected = field))
                ..onUpdate = (d) {
                  final now = _design!.element(field);
                  _update(
                      field,
                      now.copyWith(
                          x: now.x + d.delta.dx / scale,
                          y: now.y + d.delta.dy / scale));
                },
            ),
          },
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(
                color: field == _selected ? _blue : Colors.black12,
                width: field == _selected ? 1.5 : 0.5,
              ),
            ),
            child: field == StickerField.barcode
                ? CustomPaint(
                    painter: _BarsPainter(StickerValues.sample.barcode))
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: switch (e.align) {
                      StickerAlign.left => Alignment.centerLeft,
                      StickerAlign.center => Alignment.center,
                      StickerAlign.right => Alignment.centerRight,
                    },
                    child: Text(
                      design.textFor(field, StickerValues.sample),
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontFamily: 'Helvetica',
                        fontFamilyFallback: const ['Arial'],
                        color: Colors.black,
                        height: 1.15,
                        // 1 pt = 0.3528 mm
                        fontSize: e.fontSize * 0.3528 * scale,
                        fontWeight:
                            e.bold ? FontWeight.bold : FontWeight.normal,
                        letterSpacing: field == StickerField.barcodeNumber
                            ? 2.5 * 0.3528 * scale
                            : 0,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // ── Selected item ki settings ──────────────────────────────────────────
  Widget _propertiesCard(StickerDesign design) {
    final field = _selected;
    final e = design.element(field);
    return _card(
      title: '${field.label} settings',
      trailing: e.visible
          ? TextButton.icon(
              onPressed: () => _update(
                  field, e.copyWith(x: (design.widthMm - e.width) / 2)),
              icon: const Icon(Icons.align_horizontal_center, size: 16),
              label: const Text('Center on sticker'),
            )
          : null,
      child: e.visible
          ? _properties(design, field, e)
          : Row(
              children: [
                const Expanded(
                  child: Text('This item is not on the sticker.',
                      style: TextStyle(fontSize: 13, color: _muted)),
                ),
                OutlinedButton.icon(
                  onPressed: () => _update(field, e.copyWith(visible: true)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add to sticker'),
                ),
              ],
            ),
    );
  }

  Widget _properties(
      StickerDesign design, StickerField field, StickerElement e) {
    final isBars = field == StickerField.barcode;

    Widget slider(String label, double value, double min, double max,
            StickerElement Function(double) apply) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(label,
                      style: const TextStyle(fontSize: 12, color: _muted)),
                ),
                Text(value.toStringAsFixed(1),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _ink)),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: SizedBox(
                height: 28,
                child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  onChanged: (v) =>
                      _update(field, apply((v * 2).roundToDouble() / 2)),
                ),
              ),
            ),
          ],
        );

    final sliders = [
      slider('Left (mm)', e.x, 0, design.widthMm, (v) => e.copyWith(x: v)),
      slider('Top (mm)', e.y, 0, design.heightMm, (v) => e.copyWith(y: v)),
      slider('Width (mm)', e.width, 3, design.widthMm,
          (v) => e.copyWith(width: v)),
      slider('Height (mm)', e.height, 2, design.heightMm,
          (v) => e.copyWith(height: v)),
      if (!isBars)
        slider(
            'Font size', e.fontSize, 5, 40, (v) => e.copyWith(fontSize: v)),
    ];

    final textStyle = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<StickerAlign>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            side: const BorderSide(color: _line),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          segments: const [
            ButtonSegment(
                value: StickerAlign.left,
                tooltip: 'Align left',
                icon: Icon(Icons.format_align_left, size: 18)),
            ButtonSegment(
                value: StickerAlign.center,
                tooltip: 'Align center',
                icon: Icon(Icons.format_align_center, size: 18)),
            ButtonSegment(
                value: StickerAlign.right,
                tooltip: 'Align right',
                icon: Icon(Icons.format_align_right, size: 18)),
          ],
          selected: {e.align},
          onSelectionChanged: (v) =>
              _update(field, e.copyWith(align: v.first)),
        ),
        IconButton(
          tooltip: 'Bold',
          isSelected: e.bold,
          onPressed: () => _update(field, e.copyWith(bold: !e.bold)),
          style: IconButton.styleFrom(
            backgroundColor: e.bold ? _tint : Colors.white,
            foregroundColor: e.bold ? _blue : _ink,
            side: const BorderSide(color: _line),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.format_bold, size: 18),
        ),
      ],
    );

    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 520 ? 2 : 1;
      final cell = (box.maxWidth - (columns - 1) * 24) / columns;
      return Wrap(
        spacing: 24,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          for (final w in sliders) SizedBox(width: cell, child: w),
          if (!isBars) SizedBox(width: cell, child: textStyle),
        ],
      );
    });
  }

  Widget _textField(
          String label, String value, ValueChanged<String> onChanged) =>
      TextFormField(
        key: ValueKey('$label-$_version'),
        initialValue: value,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13),
        decoration: _inputDecoration(label),
      );

  InputDecoration _inputDecoration(String label) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c));
    return InputDecoration(
      labelText: label,
      isDense: true,
      enabledBorder: border(_line),
      focusedBorder: border(_blue),
      errorBorder: border(Colors.red),
      focusedErrorBorder: border(Colors.red),
    );
  }

  /// Sirf range ke andar wali value lagti hai, taake type karte waqt
  /// ("1" → "100") sticker beech mein na bigre.
  Widget _numberField(String label, double value, double min, double max,
          ValueChanged<double> onChanged) =>
      TextFormField(
        key: ValueKey('$label-$_version'),
        initialValue: value.toStringAsFixed(0),
        keyboardType: TextInputType.number,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (t) {
          final v = double.tryParse(t ?? '');
          return v == null || v < min || v > max
              ? '${min.toInt()} - ${max.toInt()}'
              : null;
        },
        onFieldSubmitted: (t) {
          final v = double.tryParse(t);
          if (v != null && v >= min && v <= max) onChanged(v);
        },
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        onChanged: (t) {
          final v = double.tryParse(t);
          // 2+ digits aane par hi lagayein.
          if (t.length >= 2 && v != null && v >= min && v <= max) {
            onChanged(v);
          }
        },
        style: const TextStyle(fontSize: 13),
        decoration: _inputDecoration(label),
      );
}

/// Item par haath lagte hi drag isi ka — warna page ka scroll jeet jata hai.
class _ItemDragRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _BarsPainter extends CustomPainter {
  final String data;
  const _BarsPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black;
    final bars = pw.Barcode.code128().make(data,
        width: size.width, height: size.height, drawText: false);
    for (final e in bars) {
      if (e is BarcodeBar && e.black) {
        canvas.drawRect(
            Rect.fromLTWH(e.left, e.top, e.width, e.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.data != data;
}
