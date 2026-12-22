import 'package:safishoe_app/core/utils/money.dart';
export '../../../sale_invoice/data/model/sale_invoice_model.dart'
    show
        SaleCartItem,
        EmployeeLookupItem,
        BankEntryLookupItem,
        PrinterLookupItem;

class SaleExchangeModel {
  final String id;
  final String exchangeNumber;
  final String branchId;
  final String? originalInvoiceId;
  final String? originalInvoiceNumber;
  final String? printerId;
  final String? cashierId;
  final String? customerId;
  final String? customerName;
  final String? branchName;
  final String? salesmanId;

  /// Jis counter par ye document hai.
  final String? counterName;
  final String? salesmanName;
  final double returnSubtotal;
  final double returnDiscount;
  final double returnTotal;
  final double newSubtotal;
  final double newDiscount;
  final double newTotal;
  final double differenceAmount;
  final double salesmanCommissionPercent;
  final double salesmanCommissionAmount;
  final String? note;
  final DateTime createdAt;
  final List<SaleExchangeReturnItemModel> returnItems;
  final List<SaleExchangeNewItemModel> newItems;
  final List<SaleExchangePaymentModel> payments;

  const SaleExchangeModel({
    required this.id,
    required this.exchangeNumber,
    required this.branchId,
    this.originalInvoiceId,
    this.originalInvoiceNumber,
    this.printerId,
    this.cashierId,
    this.customerId,
    this.customerName,
    this.branchName,
    this.salesmanId,
    this.counterName,
    this.salesmanName,
    required this.returnSubtotal,
    required this.returnDiscount,
    required this.returnTotal,
    required this.newSubtotal,
    required this.newDiscount,
    required this.newTotal,
    required this.differenceAmount,
    this.salesmanCommissionPercent = 0,
    this.salesmanCommissionAmount = 0,
    this.note,
    required this.createdAt,
    this.returnItems = const [],
    this.newItems = const [],
    this.payments = const [],
  });

  /// >0 => customer se extra collect hua, <0 => customer ko refund hua, 0 => even swap
  String get differenceLabel {
    if (differenceAmount > 0) return 'Collect';
    if (differenceAmount < 0) return 'Refund';
    return 'Even';
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory SaleExchangeModel.fromJson(
    Map<String, dynamic> json, {
    List<SaleExchangeReturnItemModel> returnItems = const [],
    List<SaleExchangeNewItemModel> newItems = const [],
    List<SaleExchangePaymentModel> payments = const [],
  }) {
    final salesmanUser =
        (json['salesman'] as Map<String, dynamic>?)?['users']
            as Map<String, dynamic>?;
    final customer = json['customers'] as Map<String, dynamic>?;
    final originalInvoice = json['sale_invoices'] as Map<String, dynamic>?;
    final branch = json['branches'] as Map<String, dynamic>?;
    final paymentsJson = payments.isNotEmpty
        ? payments
        : ((json['sale_exchange_payments'] as List?) ?? const [])
              .map(
                (e) => SaleExchangePaymentModel.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList();
    final newItemsJson = newItems.isNotEmpty
        ? newItems
        : ((json['sale_exchange_new_items'] as List?) ?? const [])
              .map(
                (e) => SaleExchangeNewItemModel.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList();
    final returnItemsJson = returnItems.isNotEmpty
        ? returnItems
        : ((json['sale_exchange_return_items'] as List?) ?? const [])
              .map(
                (e) => SaleExchangeReturnItemModel.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList();
    return SaleExchangeModel(
      id: json['id']?.toString() ?? '',
      exchangeNumber: json['exchange_number']?.toString() ?? '',
      branchId: json['branch_id']?.toString() ?? '',
      originalInvoiceId: json['original_invoice_id']?.toString(),
      originalInvoiceNumber: originalInvoice?['invoice_number']?.toString(),
      printerId: json['printer_id']?.toString(),
      cashierId: json['cashier_id']?.toString(),
      customerId: json['customer_id']?.toString(),
      customerName: customer?['name']?.toString(),
      branchName: branch?['branch_name']?.toString(),
      counterName:
          ((json['branch_counters'] ??
                      (json['sale_invoices'] as Map?)?['branch_counters'])
                  as Map?)?['name']
              ?.toString(),
      salesmanId: json['salesman_id']?.toString(),
      salesmanName: salesmanUser?['username']?.toString(),
      returnSubtotal: _toDouble(json['return_subtotal']),
      returnDiscount: _toDouble(json['return_discount']),
      returnTotal: _toDouble(json['return_total']),
      newSubtotal: _toDouble(json['new_subtotal']),
      newDiscount: _toDouble(json['new_discount']),
      newTotal: _toDouble(json['new_total']),
      differenceAmount: _toDouble(json['difference_amount']),
      salesmanCommissionPercent: _toDouble(json['salesman_commission_percent']),
      salesmanCommissionAmount: _toDouble(json['salesman_commission_amount']),
      note: json['note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      returnItems: returnItemsJson,
      newItems: newItemsJson,
      payments: paymentsJson,
    );
  }
}

/// Local input for a payment leg to insert against a saved exchange —
/// direction tells the DB trigger whether to bump received_amount_in_exchange
/// (collect) or return_amount_in_exchange (refund) on branch_cash_counter.
class ExchangePaymentInput {
  final String direction; // collect | refund
  final String type; // cash | card
  final double amount;
  final String? bankEntryId;

  const ExchangePaymentInput({
    required this.direction,
    required this.type,
    required this.amount,
    this.bankEntryId,
  });
}

class SaleExchangePaymentModel {
  final String id;
  final String saleExchangeId;
  final String branchId;
  final String? bankEntryId;
  final String direction; // collect | refund
  final String paymentType; // cash | card
  final double amount;
  final DateTime createdAt;

  const SaleExchangePaymentModel({
    required this.id,
    required this.saleExchangeId,
    required this.branchId,
    this.bankEntryId,
    required this.direction,
    required this.paymentType,
    required this.amount,
    required this.createdAt,
  });

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  factory SaleExchangePaymentModel.fromJson(Map<String, dynamic> json) {
    return SaleExchangePaymentModel(
      id: json['id']?.toString() ?? '',
      saleExchangeId: json['sale_exchange_id']?.toString() ?? '',
      branchId: json['branch_id']?.toString() ?? '',
      bankEntryId: json['bank_entry_id']?.toString(),
      direction: json['direction']?.toString() ?? 'collect',
      paymentType: json['payment_type']?.toString() ?? 'cash',
      amount: _toDouble(json['amount']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class SaleExchangeReturnItemModel {
  final String id;
  final String saleExchangeId;
  final String branchStockId;
  final String? originalSaleInvoiceItemId;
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

  final String? productName;
  final String? sizeName;
  final String? colorName;
  final String? brandName;
  final String? categoryName;
  final String? typeName;

  const SaleExchangeReturnItemModel({
    required this.id,
    required this.saleExchangeId,
    required this.branchStockId,
    this.originalSaleInvoiceItemId,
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

  factory SaleExchangeReturnItemModel.fromJson(Map<String, dynamic> json) {
    return SaleExchangeReturnItemModel(
      id: json['id']?.toString() ?? '',
      saleExchangeId: json['sale_exchange_id']?.toString() ?? '',
      branchStockId: json['branch_stock_id']?.toString() ?? '',
      originalSaleInvoiceItemId: json['original_sale_invoice_item_id']
          ?.toString(),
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

class SaleExchangeNewItemModel {
  final String id;
  final String saleExchangeId;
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

  final String? productName;
  final String? sizeName;
  final String? colorName;
  final String? brandName;
  final String? categoryName;
  final String? typeName;

  const SaleExchangeNewItemModel({
    required this.id,
    required this.saleExchangeId,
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

  factory SaleExchangeNewItemModel.fromJson(Map<String, dynamic> json) {
    return SaleExchangeNewItemModel(
      id: json['id']?.toString() ?? '',
      saleExchangeId: json['sale_exchange_id']?.toString() ?? '',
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

/// Local cart row for the "returning" side of the exchange UI — built from
/// the original invoice's items, quantity starts at 0 until the cashier
/// opts a line in (capped at maxQuantity = sold on that line minus what was
/// already returned/exchanged earlier).
class ReturnCartItem {
  /// Original sale invoice item ki id. Pichle exchange mein mili item ke liye
  /// khali ('') — us ke liye [originalExchangeItemId] set hoti hai.
  final String originalItemId;

  /// Pichle exchange ki `sale_exchange_new_items` row — "exchange ki hui item
  /// dobara exchange" ke liye. Invoice item ke liye null.
  final String? originalExchangeItemId;

  /// Kahan se aayi, e.g. "EXC-000001" (sirf exchange-mili items ke liye).
  final String? sourceLabel;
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
  final int maxQuantity;

  /// Invoice par asal mein kitne bike the (maxQuantity se zyada ho sakta hai
  /// agar kuch pehle return ho chuke hon).
  final int soldQuantity;
  final int quantity;
  final double salePrice;
  final double purchasePrice;
  final double discountPct;

  /// Buy 1 Get 1 offer mein bika — return/exchange nahi ho sakta
  /// (maxQuantity 0 rehta hai).
  final bool isB1g1;

  const ReturnCartItem({
    required this.originalItemId,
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
    required this.maxQuantity,
    int? soldQuantity,
    required this.quantity,
    required this.salePrice,
    required this.purchasePrice,
    required this.discountPct,
    this.isB1g1 = false,
    this.originalExchangeItemId,
    this.sourceLabel,
  }) : soldQuantity = soldQuantity ?? maxQuantity;

  /// Cart mein is line ki pehchan (invoice item id ya exchange item id).
  String get key => originalExchangeItemId ?? originalItemId;

  /// Pichle exchange mein mili item hai?
  bool get isFromExchange => originalExchangeItemId != null;

  /// Bina invoice ke exchange mein stock se chuni hui line (invoice item nahi).
  bool get isManual => originalItemId.startsWith(manualPrefix);
  static const manualPrefix = 'manual:';

  int get alreadyReturned => isB1g1 ? 0 : soldQuantity - maxQuantity;

  double get discountAmount => roundMoney(salePrice * discountPct / 100);
  double get netPrice => salePrice - discountAmount;
  double get lineTotal => netPrice * quantity;

  ReturnCartItem copyWith({int? quantity, double? salePrice}) {
    return ReturnCartItem(
      originalItemId: originalItemId,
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
      maxQuantity: maxQuantity,
      soldQuantity: soldQuantity,
      quantity: quantity ?? this.quantity,
      salePrice: salePrice ?? this.salePrice,
      purchasePrice: purchasePrice,
      discountPct: discountPct,
      isB1g1: isB1g1,
      originalExchangeItemId: originalExchangeItemId,
      sourceLabel: sourceLabel,
    );
  }
}
