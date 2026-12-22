import 'package:safishoe_app/core/service/print/receipt_options.dart';
import 'package:safishoe_app/core/utils/money.dart';

class SaleInvoiceModel {
  final String id;
  final String invoiceNumber;
  final String branchId;
  final String? printerId;
  final String? cashierId;
  final String? customerId;
  final String? customerName;
  final String? branchName;
  final String? salesmanId;

  /// Jis counter par ye document hai.
  final String? counterName;
  final String? salesmanName;
  final String? managerId;
  final String? managerName;
  final double subtotal;
  final double totalDiscount;
  final double invoiceDiscount;

  /// Is invoice par use hue loyalty points (1 point = Rs 1) — ye raqam
  /// [invoiceDiscount] mein pehle se shamil hai.
  final int pointsRedeemed;
  final double totalAmount;
  final double salesmanCommissionPercent;
  final double salesmanCommissionAmount;
  final double managerCommissionPercent;
  final double managerCommissionAmount;
  final String? note;
  final DateTime createdAt;
  final List<SaleInvoiceItemModel> items;
  final List<SaleInvoicePaymentModel> payments;
  final bool hasReturn;
  final bool hasExchange;

  /// Is invoice par ab tak hue sab returns ka total (sale_returns.total_amount).
  final double returnedAmount;

  /// Exchanges ka farq — customer ne extra diya (+) ya wapas liya (−).
  final double exchangeDifference;

  const SaleInvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.branchId,
    this.printerId,
    this.cashierId,
    this.customerId,
    this.customerName,
    this.branchName,
    this.salesmanId,
    this.counterName,
    this.salesmanName,
    this.managerId,
    this.managerName,
    required this.subtotal,
    required this.totalDiscount,
    this.invoiceDiscount = 0,
    this.pointsRedeemed = 0,
    required this.totalAmount,
    this.salesmanCommissionPercent = 0,
    this.salesmanCommissionAmount = 0,
    this.managerCommissionPercent = 0,
    this.managerCommissionAmount = 0,
    this.note,
    required this.createdAt,
    this.items = const [],
    this.payments = const [],
    this.hasReturn = false,
    this.hasExchange = false,
    this.returnedAmount = 0,
    this.exchangeDifference = 0,
  });

  /// Returns aur exchanges ke baad invoice ki asal (net) sale.
  double get netAmount => totalAmount - returnedAmount + exchangeDifference;

  /// Item-wise + invoice-wise dono discount.
  double get allDiscount => totalDiscount + invoiceDiscount;

  /// Invoice-wise discount (branch %, bulk tier, extra) items ke net total ka
  /// kitna hissa tha — return/exchange mein customer ko wahi raqam wapas
  /// milni chahiye jo us ne asal mein di thi.
  double get invoiceDiscountRate {
    final itemsNet = totalAmount + invoiceDiscount;
    return invoiceDiscount > 0 && itemsNet > 0 ? invoiceDiscount / itemsNet : 0;
  }

  /// Item ka apna discount % aur invoice-wise discount milakar asal % (2 decimals).
  double effectiveDiscountPct(double itemPct) =>
      roundMoney(100 - (100 - itemPct) * (1 - invoiceDiscountRate));

  /// Payments se resolve hone wala payment type (cash/card/cash+card) — display ke liye.
  String get paymentTypeLabel {
    if (payments.isEmpty) return '—';
    final types = payments.map((p) => p.paymentType).toSet();
    if (types.length > 1) return 'cash + card';
    return types.first;
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory SaleInvoiceModel.fromJson(
    Map<String, dynamic> json, {
    List<SaleInvoiceItemModel> items = const [],
    List<SaleInvoicePaymentModel> payments = const [],
  }) {
    final salesmanUser =
        (json['salesman'] as Map<String, dynamic>?)?['users']
            as Map<String, dynamic>?;
    final managerUser =
        (json['manager'] as Map<String, dynamic>?)?['users']
            as Map<String, dynamic>?;
    final customer = json['customers'] as Map<String, dynamic>?;
    final branch = json['branches'] as Map<String, dynamic>?;
    final paymentsJson = payments.isNotEmpty
        ? payments
        : ((json['sale_invoice_payments'] as List?) ?? const [])
              .map(
                (e) =>
                    SaleInvoicePaymentModel.fromJson(e as Map<String, dynamic>),
              )
              .toList();
    final itemsJson = items.isNotEmpty
        ? items
        : ((json['sale_invoice_items'] as List?) ?? const [])
              .map(
                (e) => SaleInvoiceItemModel.fromJson(e as Map<String, dynamic>),
              )
              .toList();
    final returnsJson = (json['sale_returns'] as List?) ?? const [];
    final exchangesJson = (json['sale_exchanges'] as List?) ?? const [];
    return SaleInvoiceModel(
      id: json['id']?.toString() ?? '',
      invoiceNumber: json['invoice_number']?.toString() ?? '',
      branchId: json['branch_id']?.toString() ?? '',
      printerId: json['printer_id']?.toString(),
      cashierId: json['cashier_id']?.toString(),
      customerId: json['customer_id']?.toString(),
      customerName: customer?['name']?.toString(),
      branchName: branch?['branch_name']?.toString(),
      counterName: (json['branch_counters'] as Map?)?['name']?.toString(),
      salesmanId: json['salesman_id']?.toString(),
      salesmanName: salesmanUser?['username']?.toString(),
      managerId: json['manager_id']?.toString(),
      managerName: managerUser?['username']?.toString(),
      subtotal: _toDouble(json['subtotal']),
      totalDiscount: _toDouble(json['total_discount']),
      invoiceDiscount: _toDouble(json['invoice_discount']),
      pointsRedeemed: _toDouble(json['points_redeemed']).toInt(),
      totalAmount: _toDouble(json['total_amount']),
      salesmanCommissionPercent: _toDouble(json['salesman_commission_percent']),
      salesmanCommissionAmount: _toDouble(json['salesman_commission_amount']),
      managerCommissionPercent: _toDouble(json['manager_commission_percent']),
      managerCommissionAmount: _toDouble(json['manager_commission_amount']),
      note: json['note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      items: itemsJson,
      payments: paymentsJson,
      hasReturn: returnsJson.isNotEmpty,
      hasExchange: exchangesJson.isNotEmpty,
      returnedAmount: returnsJson.fold<double>(
        0,
        (s, r) => s + _toDouble((r as Map)['total_amount']),
      ),
      exchangeDifference: exchangesJson.fold<double>(
        0,
        (s, r) => s + _toDouble((r as Map)['difference_amount']),
      ),
    );
  }
}

/// One payment leg to insert for an invoice/return — a 'cash + card' sale
/// results in two of these (one 'cash', one 'card') against the same invoice.
class PaymentInput {
  final String type; // cash | card
  final double amount;
  final String? bankEntryId;

  const PaymentInput({
    required this.type,
    required this.amount,
    this.bankEntryId,
  });
}

class SaleInvoicePaymentModel {
  final String id;
  final String saleInvoiceId;
  final String branchId;
  final String? bankEntryId;
  final String paymentType; // cash | card
  final double amount;
  final DateTime createdAt;

  const SaleInvoicePaymentModel({
    required this.id,
    required this.saleInvoiceId,
    required this.branchId,
    this.bankEntryId,
    required this.paymentType,
    required this.amount,
    required this.createdAt,
  });

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory SaleInvoicePaymentModel.fromJson(Map<String, dynamic> json) {
    return SaleInvoicePaymentModel(
      id: json['id']?.toString() ?? '',
      saleInvoiceId: json['sale_invoice_id']?.toString() ?? '',
      branchId: json['branch_id']?.toString() ?? '',
      bankEntryId: json['bank_entry_id']?.toString(),
      paymentType: json['payment_type']?.toString() ?? 'cash',
      amount: _toDouble(json['amount']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class SaleInvoiceItemModel {
  final String id;
  final String saleInvoiceId;
  final String branchStockId;
  final String productId;
  final String? sizeId;
  final String? colorId;
  final String? brandId;
  final String? categoryId;
  final String? typeId;
  final String? barcode;
  final int quantity;
  final double salePrice;
  final double purchasePrice;
  final double discountPct;
  final double discount;
  final double totalPrice;

  /// Buy 1 Get 1 offer wali line — return/exchange nahi ho sakti.
  final bool isB1g1;

  /// Is line ke kitne units B1G1 mein free gaye.
  final int b1g1FreeQty;

  final String? productName;
  final String? sizeName;
  final String? colorName;
  final String? brandName;
  final String? categoryName;
  final String? typeName;

  const SaleInvoiceItemModel({
    required this.id,
    required this.saleInvoiceId,
    required this.branchStockId,
    required this.productId,
    this.sizeId,
    this.colorId,
    this.brandId,
    this.categoryId,
    this.typeId,
    this.barcode,
    required this.quantity,
    required this.salePrice,
    required this.purchasePrice,
    required this.discountPct,
    required this.discount,
    required this.totalPrice,
    this.isB1g1 = false,
    this.b1g1FreeQty = 0,
    this.productName,
    this.sizeName,
    this.colorName,
    this.brandName,
    this.categoryName,
    this.typeName,
  });

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory SaleInvoiceItemModel.fromJson(Map<String, dynamic> json) {
    return SaleInvoiceItemModel(
      id: json['id']?.toString() ?? '',
      saleInvoiceId: json['sale_invoice_id']?.toString() ?? '',
      branchStockId: json['branch_stock_id']?.toString() ?? '',
      productId: json['product_id']?.toString() ?? '',
      sizeId: json['size_id']?.toString(),
      colorId: json['color_id']?.toString(),
      brandId: json['brand_id']?.toString(),
      categoryId: json['category_id']?.toString(),
      typeId: json['type_id']?.toString(),
      barcode: json['barcode']?.toString(),
      quantity: (json['quantity'] as num? ?? 0).toInt(),
      salePrice: _toDouble(json['sale_price']),
      purchasePrice: _toDouble(json['purchase_price']),
      discountPct: _toDouble(json['discount_pct']),
      discount: _toDouble(json['discount']),
      totalPrice: _toDouble(json['total_price']),
      isB1g1: json['is_b1g1'] as bool? ?? false,
      b1g1FreeQty: (json['b1g1_free_qty'] as num? ?? 0).toInt(),
      productName:
          (json['products'] as Map<String, dynamic>?)?['article_name']
              as String?,
      sizeName: (json['sizes'] as Map<String, dynamic>?)?['number'] as String?,
      colorName: (json['colors'] as Map<String, dynamic>?)?['name'] as String?,
      brandName: (json['brands'] as Map<String, dynamic>?)?['name'] as String?,
      categoryName:
          (json['categories'] as Map<String, dynamic>?)?['name'] as String?,
      typeName: (json['types'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }
}

/// Local cart item used in the sale invoice UI before saving
class SaleCartItem {
  final String branchStockId;
  final String barcode;
  final String productId;
  final String productName;
  final String sizeId;
  final String sizeName;
  final String colorId;
  final String colorName;
  final String brandId;
  final String brandName;
  final String categoryId;
  final String categoryName;
  final String typeId;
  final String typeName;
  final int availableStock;
  int quantity;
  double salePrice;
  final double purchasePrice;
  double discountPct;

  /// Buy 1 Get 1 — kis offer mein hai (null = offer nahi laga) aur is line
  /// ke kitne units free hain. Provider cart badalte hi dobara nikalta hai.
  final String? b1g1OfferId;
  final int b1g1FreeQty;

  SaleCartItem({
    required this.branchStockId,
    required this.barcode,
    required this.productId,
    required this.productName,
    required this.sizeId,
    required this.sizeName,
    required this.colorId,
    required this.colorName,
    required this.brandId,
    required this.brandName,
    required this.categoryId,
    required this.categoryName,
    required this.typeId,
    required this.typeName,
    required this.availableStock,
    required this.quantity,
    required this.salePrice,
    required this.purchasePrice,
    required this.discountPct,
    this.b1g1OfferId,
    this.b1g1FreeQty = 0,
  });

  bool get isB1g1 => b1g1OfferId != null;
  double get discountAmount => roundMoney(salePrice * discountPct / 100);
  double get netPrice => salePrice - discountAmount;

  /// Free units ki qeemat (poori sale price).
  double get b1g1Discount => b1g1FreeQty * netPrice;
  double get lineTotal => roundMoney(netPrice * quantity - b1g1Discount);

  SaleCartItem copyWith({
    int? quantity,
    double? salePrice,
    double? discountPct,
    String? b1g1OfferId,
    bool clearB1g1 = false,
    int? b1g1FreeQty,
    int? availableStock,
  }) {
    return SaleCartItem(
      branchStockId: branchStockId,
      barcode: barcode,
      productId: productId,
      productName: productName,
      sizeId: sizeId,
      sizeName: sizeName,
      colorId: colorId,
      colorName: colorName,
      brandId: brandId,
      brandName: brandName,
      categoryId: categoryId,
      categoryName: categoryName,
      typeId: typeId,
      typeName: typeName,
      availableStock: availableStock ?? this.availableStock,
      quantity: quantity ?? this.quantity,
      salePrice: salePrice ?? this.salePrice,
      purchasePrice: purchasePrice,
      discountPct: discountPct ?? this.discountPct,
      b1g1OfferId: clearB1g1 ? null : b1g1OfferId ?? this.b1g1OfferId,
      b1g1FreeQty: clearB1g1 ? 0 : b1g1FreeQty ?? this.b1g1FreeQty,
    );
  }
}

/// Lightweight employee lookup (salesman / manager) with default commission %
class EmployeeLookupItem {
  final String id; // employee_salary.id
  final String
  userId; // users.id — cashier_id is a users FK, not employee_salary
  final String name;
  final String role;
  final double commissionPercent;

  const EmployeeLookupItem({
    required this.id,
    this.userId = '',
    required this.name,
    required this.role,
    required this.commissionPercent,
  });

  @override
  bool operator ==(Object other) =>
      other is EmployeeLookupItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Lightweight bank entry lookup (for card sales)
class BankEntryLookupItem {
  final String id;
  final String label;

  const BankEntryLookupItem({required this.id, required this.label});

  @override
  bool operator ==(Object other) =>
      other is BankEntryLookupItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Lightweight printer lookup. [label] is the printer head's name — also
/// used to match the physical OS printer for direct silent printing on
/// desktop. [address]/[phoneNumber] come from the same printer head record
/// and are printed on the receipt as the shop's branch header.
class PrinterLookupItem {
  final String id;
  final String label;
  final String address;
  final String phoneNumber;
  final String imageUrl;

  /// Receipt header design (printer head ki settings) — left | center | right.
  final String logoPosition;
  final bool showLogo;
  final bool showName;
  final bool showPhone;
  final bool showAddress;

  /// Baqi receipt sections (customer, totals, payments, notes ...).
  final ReceiptOptions options;

  const PrinterLookupItem({
    required this.id,
    required this.label,
    this.address = '',
    this.phoneNumber = '',
    this.imageUrl = '',
    this.logoPosition = 'center',
    this.showLogo = true,
    this.showName = true,
    this.showPhone = true,
    this.showAddress = true,
    this.options = const ReceiptOptions(),
  });

  /// `printer_heads` row (select `*`) -> lookup item. [id] caller deta hai
  /// (assign_printer id ya printer head id).
  factory PrinterLookupItem.fromHead(String id, Map<String, dynamic>? head) =>
      PrinterLookupItem(
        id: id,
        label: head?['name']?.toString() ?? 'Printer',
        address: head?['address']?.toString() ?? '',
        phoneNumber: head?['phone_number']?.toString() ?? '',
        imageUrl: head?['image_url']?.toString() ?? '',
        logoPosition: head?['logo_position']?.toString() ?? 'center',
        showLogo: head?['show_logo'] as bool? ?? true,
        showName: head?['show_name'] as bool? ?? true,
        showPhone: head?['show_phone'] as bool? ?? true,
        showAddress: head?['show_address'] as bool? ?? true,
        options: ReceiptOptions.fromMap(
          head?['receipt_options'] as Map<String, dynamic>?,
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is PrinterLookupItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
