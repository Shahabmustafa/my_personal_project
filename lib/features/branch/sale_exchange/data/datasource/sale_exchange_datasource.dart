import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../branch_counters/data/counter_filter.dart';
import '../model/sale_exchange_model.dart';

class SaleExchangeDatasource {
  final SupabaseClient _client;
  SaleExchangeDatasource(this._client);

  Future<String> generateExchangeNumber() async {
    final res = await _client.rpc('generate_sale_exchange_number');
    return res as String;
  }

  // ── Save exchange: header + return items + new items + payment(s) ───────
  // Stock sync (return items add stock back, new items subtract), cash
  // counter sync (received_amount_in_exchange / return_amount_in_exchange)
  // aur salesman commission sync sab database triggers khud handle karte
  // hain (sale_exchange supabase_migration.sql) — bilkul sale_invoice /
  // sale_return ke triggers jaisa.

  Future<SaleExchangeModel> saveExchange({
    required String exchangeNumber,
    required String branchId,
    // Cash counter kis branch ka badle (original invoice ki branch) — branchId se
    // alag ho to cross-branch exchange hai.
    String? cashBranchId,
    String? originalInvoiceId,
    String? printerId,
    String? cashierId,
    String? customerId,
    String? salesmanId,
    required double returnSubtotal,
    required double returnDiscount,
    required double returnTotal,
    required double newSubtotal,
    required double newDiscount,
    required double newTotal,
    required double differenceAmount,
    required double salesmanCommissionPercent,
    required double salesmanCommissionAmount,
    String? note,
    required List<ReturnCartItem> returnItems,
    required List<SaleCartItem> newItems,
    required List<ExchangePaymentInput> payments,
  }) async {
    final exchangeRes = await _client
        .from('sale_exchanges')
        .insert({
          'exchange_number': exchangeNumber,
          'branch_id': branchId,
          'original_invoice_id': originalInvoiceId,
          'printer_id': printerId,
          'cashier_id': cashierId,
          'customer_id': customerId,
          'salesman_id': salesmanId,
          'return_subtotal': returnSubtotal,
          'return_discount': returnDiscount,
          'return_total': returnTotal,
          'new_subtotal': newSubtotal,
          'new_discount': newDiscount,
          'new_total': newTotal,
          'difference_amount': differenceAmount,
          'salesman_commission_percent': salesmanCommissionPercent,
          'salesman_commission_amount': salesmanCommissionAmount,
          'note': note,
        })
        .select()
        .single();

    final exchange = SaleExchangeModel.fromJson(exchangeRes);

    if (returnItems.isNotEmpty) {
      await _client
          .from('sale_exchange_return_items')
          .insert(
            returnItems
                .map(
                  (item) => {
                    'sale_exchange_id': exchange.id,
                    'branch_id': branchId,
                    'branch_stock_id': item.branchStockId,
                    // Invoice item ya (dobara exchange mein) pichle exchange ki item.
                    'original_sale_invoice_item_id':
                        item.originalItemId.isEmpty || item.isManual
                        ? null
                        : item.originalItemId,
                    'original_exchange_new_item_id':
                        item.originalExchangeItemId,
                    'product_id': item.productId,
                    'size_id': item.sizeId,
                    'color_id': item.colorId,
                    'brand_id': item.brandId,
                    'category_id': item.categoryId,
                    'type_id': item.typeId,
                    'barcode': item.barcode,
                    'quantity': item.quantity,
                    'sale_price': item.salePrice,
                    'purchase_price': item.purchasePrice,
                    'discount_pct': item.discountPct,
                    'discount': item.discountAmount * item.quantity,
                    'total_price': item.lineTotal,
                  },
                )
                .toList(),
          );
    }

    if (newItems.isNotEmpty) {
      await _client
          .from('sale_exchange_new_items')
          .insert(
            newItems
                .map(
                  (item) => {
                    'sale_exchange_id': exchange.id,
                    'branch_id': branchId,
                    'branch_stock_id': item.branchStockId,
                    'product_id': item.productId,
                    'size_id': item.sizeId,
                    'color_id': item.colorId,
                    'brand_id': item.brandId,
                    'category_id': item.categoryId,
                    'type_id': item.typeId,
                    'barcode': item.barcode,
                    'quantity': item.quantity,
                    'sale_price': item.salePrice,
                    'purchase_price': item.purchasePrice,
                    'discount_pct': item.discountPct,
                    'discount': item.discountAmount * item.quantity,
                    'total_price': item.lineTotal,
                  },
                )
                .toList(),
          );
    }

    if (payments.isNotEmpty) {
      await _client
          .from('sale_exchange_payments')
          .insert(
            payments
                .map(
                  (p) => {
                    'sale_exchange_id': exchange.id,
                    'branch_id': branchId,
                    if (cashBranchId != null && cashBranchId != branchId)
                      'cash_branch_id': cashBranchId,
                    'bank_entry_id': p.bankEntryId,
                    'direction': p.direction,
                    'payment_type': p.type,
                    'amount': p.amount,
                  },
                )
                .toList(),
          );
    }

    return exchange;
  }

  // ── Pichle exchanges mein mili items (dobara exchange ke liye) ─────────

  /// Is invoice se hue exchanges mein jo naye items customer ko mile, aur
  /// jitne wapas nahi hue — taake wo dobara exchange (wapas / badalna) ho sakein.
  Future<List<ReturnCartItem>> fetchReceivedItems(String invoiceId) async {
    final res = await _client
        .from('sale_exchanges')
        .select(
          'exchange_number, '
          'sale_exchange_new_items(id, branch_stock_id, product_id, size_id, color_id, '
          'brand_id, category_id, type_id, barcode, quantity, sale_price, purchase_price, '
          'discount_pct, products(article_name), sizes(number), colors(name), brands(name), '
          'categories(name), types(name)), '
          'sale_exchange_return_items(original_exchange_new_item_id, quantity)',
        )
        .eq('original_invoice_id', invoiceId)
        .order('created_at', ascending: true);

    final rows = res as List;
    // Kis new item ki kitni quantity pehle hi wapas ho chuki.
    final returned = <String, int>{};
    for (final ex in rows) {
      for (final r
          in ((ex as Map)['sale_exchange_return_items'] as List? ?? const [])) {
        final id = (r as Map)['original_exchange_new_item_id']?.toString();
        if (id == null) continue;
        returned[id] =
            (returned[id] ?? 0) + ((r['quantity'] as num?)?.toInt() ?? 0);
      }
    }

    String? name(dynamic j, String col) => (j as Map?)?[col] as String?;
    double num0(dynamic v) => (v as num?)?.toDouble() ?? 0;

    final items = <ReturnCartItem>[];
    for (final ex in rows) {
      final label = (ex as Map)['exchange_number']?.toString();
      for (final n in (ex['sale_exchange_new_items'] as List? ?? const [])) {
        final m = n as Map<String, dynamic>;
        final id = m['id'].toString();
        final qty = (m['quantity'] as num?)?.toInt() ?? 0;
        final left = (qty - (returned[id] ?? 0)).clamp(0, qty);
        items.add(
          ReturnCartItem(
            originalItemId: '',
            originalExchangeItemId: id,
            sourceLabel: label,
            branchStockId: m['branch_stock_id']?.toString() ?? '',
            barcode: m['barcode']?.toString() ?? '',
            productId: m['product_id']?.toString() ?? '',
            productName: name(m['products'], 'article_name') ?? '',
            sizeId: m['size_id']?.toString() ?? '',
            sizeName: name(m['sizes'], 'number') ?? '',
            colorId: m['color_id']?.toString() ?? '',
            colorName: name(m['colors'], 'name') ?? '',
            brandId: m['brand_id']?.toString() ?? '',
            brandName: name(m['brands'], 'name') ?? '',
            categoryId: m['category_id']?.toString() ?? '',
            categoryName: name(m['categories'], 'name') ?? '',
            typeId: m['type_id']?.toString() ?? '',
            typeName: name(m['types'], 'name') ?? '',
            maxQuantity: left,
            soldQuantity: qty,
            quantity: 0,
            salePrice: num0(m['sale_price']),
            purchasePrice: num0(m['purchase_price']),
            discountPct: num0(m['discount_pct']),
          ),
        );
      }
    }
    return items;
  }

  // ── Fetch exchanges ──────────────────────────────────────────────────────

  static const _exchangeSelect =
      '*, sale_exchange_payments(direction, payment_type, amount), customers(name), branch_counters(name), sale_invoices(invoice_number, branch_counters(name))';

  Future<List<SaleExchangeModel>> fetchExchanges(
    String branchId, {
    String? counterId,
  }) async {
    var query = _client
        .from('sale_exchanges')
        .select(_exchangeSelect)
        .eq('branch_id', branchId);
    if (counterId != null) {
      query = query.or(await counterOrFilter(_client, branchId, counterId));
    }
    final res = await query.order('created_at', ascending: false);

    return (res as List)
        .map((e) => SaleExchangeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Sirf logged-in salesman ke apne exchanges — salesman dashboard ki
  /// "My Exchanges" screen ke liye.
  Future<List<SaleExchangeModel>> fetchExchangesBySalesman(
    String branchId,
    String salesmanId,
  ) async {
    final res = await _client
        .from('sale_exchanges')
        .select(_exchangeSelect)
        .eq('branch_id', branchId)
        .eq('salesman_id', salesmanId)
        .order('created_at', ascending: false);

    return (res as List)
        .map((e) => SaleExchangeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
