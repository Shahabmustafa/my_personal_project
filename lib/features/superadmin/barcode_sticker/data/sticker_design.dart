import 'package:supabase_flutter/supabase_flutter.dart';

/// Sticker par aa sakne wali cheezein.
enum StickerField {
  shopName('Shop Name'),
  article('Article'),
  size('Size'),
  color('Color'),
  category('Category'),
  type('Type'),
  price('Sale Price'),
  barcode('Barcode Bars'),
  barcodeNumber('Barcode Number'),
  customText('Custom Text');

  final String label;
  const StickerField(this.label);
}

enum StickerAlign { left, center, right }

/// Ek cheez ki jagah — sab naap millimeter mein, [fontSize] points mein.
class StickerElement {
  final bool visible;
  final double x, y, width, height, fontSize;
  final bool bold;
  final StickerAlign align;

  const StickerElement({
    this.visible = true,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.fontSize = 10,
    this.bold = true,
    this.align = StickerAlign.center,
  });

  StickerElement copyWith({
    bool? visible,
    double? x,
    double? y,
    double? width,
    double? height,
    double? fontSize,
    bool? bold,
    StickerAlign? align,
  }) =>
      StickerElement(
        visible: visible ?? this.visible,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        fontSize: fontSize ?? this.fontSize,
        bold: bold ?? this.bold,
        align: align ?? this.align,
      );

  Map<String, dynamic> toJson() => {
        'visible': visible,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'font_size': fontSize,
        'bold': bold,
        'align': align.name,
      };

  factory StickerElement.fromJson(Map<String, dynamic> j, StickerElement d) {
    double n(String k, double fallback) =>
        (j[k] as num?)?.toDouble() ?? fallback;
    return StickerElement(
      visible: j['visible'] as bool? ?? d.visible,
      x: n('x', d.x),
      y: n('y', d.y),
      width: n('width', d.width),
      height: n('height', d.height),
      fontSize: n('font_size', d.fontSize),
      bold: j['bold'] as bool? ?? d.bold,
      align: StickerAlign.values.asNameMap()[j['align']] ?? d.align,
    );
  }
}

/// Print / preview ke liye ek article ki values.
class StickerValues {
  final String barcode, article, size, color, category, type;
  final double salePrice;

  const StickerValues({
    required this.barcode,
    this.article = '',
    this.size = '',
    this.color = '',
    this.category = '',
    this.type = '',
    this.salePrice = 0,
  });

  static const sample = StickerValues(
    barcode: '1234567890128',
    article: 'SF-1024',
    size: '42',
    color: 'Black',
    category: 'Gents',
    type: 'Formal',
    salePrice: 2500,
  );
}

class StickerDesign {
  final double widthMm, heightMm;
  final String shopName, customText;
  final Map<StickerField, StickerElement> elements;

  const StickerDesign({
    this.widthMm = 100,
    this.heightMm = 50,
    this.shopName = 'Safi Shoe',
    this.customText = 'Thank you',
    this.elements = _defaults,
  });

  /// Pehle wala fixed sticker: shop name, article/size/color, barcode, number.
  static const _defaults = <StickerField, StickerElement>{
    StickerField.shopName:
        StickerElement(x: 7, y: 3.5, width: 86, height: 5.5, fontSize: 13),
    StickerField.article: StickerElement(
        x: 7, y: 10, width: 44, height: 5, fontSize: 12,
        align: StickerAlign.right),
    StickerField.size:
        StickerElement(x: 53, y: 10, width: 12, height: 5, fontSize: 12),
    StickerField.color: StickerElement(
        x: 67, y: 10, width: 26, height: 5, fontSize: 12,
        align: StickerAlign.left),
    StickerField.barcode:
        StickerElement(x: 7, y: 16, width: 86, height: 13),
    StickerField.barcodeNumber:
        StickerElement(x: 7, y: 30, width: 86, height: 4.5, fontSize: 9),
    StickerField.category: StickerElement(
        visible: false, x: 7, y: 36, width: 28, height: 4.5, fontSize: 9),
    StickerField.type: StickerElement(
        visible: false, x: 36, y: 36, width: 28, height: 4.5, fontSize: 9),
    StickerField.price: StickerElement(
        visible: false, x: 65, y: 36, width: 28, height: 5, fontSize: 12),
    StickerField.customText: StickerElement(
        visible: false, x: 7, y: 43, width: 86, height: 4.5, fontSize: 9),
  };

  StickerElement element(StickerField f) => elements[f] ?? _defaults[f]!;

  /// Field par print hone wala text.
  String textFor(StickerField f, StickerValues v) => switch (f) {
        StickerField.shopName => shopName,
        StickerField.article => v.article,
        StickerField.size => v.size,
        StickerField.color => v.color,
        StickerField.category => v.category,
        StickerField.type => v.type,
        StickerField.price =>
          v.salePrice > 0 ? 'Rs. ${v.salePrice.toStringAsFixed(0)}' : '',
        StickerField.barcode || StickerField.barcodeNumber => v.barcode,
        StickerField.customText => customText,
      };

  StickerDesign copyWith({
    double? widthMm,
    double? heightMm,
    String? shopName,
    String? customText,
    Map<StickerField, StickerElement>? elements,
  }) =>
      StickerDesign(
        widthMm: widthMm ?? this.widthMm,
        heightMm: heightMm ?? this.heightMm,
        shopName: shopName ?? this.shopName,
        customText: customText ?? this.customText,
        elements: elements ?? this.elements,
      );

  StickerDesign withElement(StickerField f, StickerElement e) =>
      copyWith(elements: {...elements, f: e});

  /// Element ko sticker ke andar rakhta hai.
  StickerElement clamp(StickerElement e) {
    final w = e.width.clamp(3.0, widthMm).toDouble();
    final h = e.height.clamp(2.0, heightMm).toDouble();
    return e.copyWith(
      width: w,
      height: h,
      x: e.x.clamp(0.0, widthMm - w).toDouble(),
      y: e.y.clamp(0.0, heightMm - h).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'width_mm': widthMm,
        'height_mm': heightMm,
        'shop_name': shopName,
        'custom_text': customText,
        'elements': {
          for (final f in StickerField.values) f.name: element(f).toJson(),
        },
      };

  factory StickerDesign.fromJson(Map<String, dynamic> j) {
    const d = StickerDesign();
    final saved = j['elements'] as Map<String, dynamic>? ?? const {};
    return StickerDesign(
      widthMm: (j['width_mm'] as num?)?.toDouble() ?? d.widthMm,
      heightMm: (j['height_mm'] as num?)?.toDouble() ?? d.heightMm,
      shopName: j['shop_name'] as String? ?? d.shopName,
      customText: j['custom_text'] as String? ?? d.customText,
      elements: {
        for (final f in StickerField.values)
          f: saved[f.name] is Map<String, dynamic>
              ? StickerElement.fromJson(
                  saved[f.name] as Map<String, dynamic>, _defaults[f]!)
              : _defaults[f]!,
      },
    );
  }
}

class StickerDesignDatasource {
  SupabaseClient get _client => Supabase.instance.client;
  static const _table = 'barcode_sticker_design';

  /// Saved design; kabhi save na hua ho to default.
  Future<StickerDesign> fetch() async {
    final row =
        await _client.from(_table).select('design').eq('id', 1).maybeSingle();
    return row == null
        ? const StickerDesign()
        : StickerDesign.fromJson(row['design'] as Map<String, dynamic>);
  }

  Future<void> save(StickerDesign design) async {
    await _client.from(_table).upsert({
      'id': 1,
      'design': design.toJson(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
