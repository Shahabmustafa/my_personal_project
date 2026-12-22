import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/sale_exchange_model.dart';
import '../provider/sale_exchange_provider.dart';

const _red = Color(0xFFE2483D);

/// Selected invoice ki lines dikhata hai — har line par checkbox + qty
/// stepper (max = us line ki original sold quantity). Cashier jo lines
/// opt-in karega wahi customer se wapas li ja rahi hain.
class SaleExchangeReturnItemsPicker extends ConsumerWidget {
  const SaleExchangeReturnItemsPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exState = ref.watch(saleExchangeProvider);
    final items = exState.returnCartItems;
    final isMobile = Responsive(context).isMobile;
    final returnable = items.where((i) => i.maxQuantity > 0).toList();
    final selectedCount = items.where((i) => i.quantity > 0).length;
    final allSelected =
        returnable.isNotEmpty && returnable.every((i) => i.quantity > 0);

    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: _box(),
        child: Text(
          exState.noInvoice
              ? 'Add the items the customer is returning'
              : 'This invoice has no items',
          style: TextStyle(color: Colors.grey.shade500),
        ),
      );
    }

    return Container(
      decoration: _box(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFF7F8FC),
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selectedCount > 0
                        ? _red.withValues(alpha: 0.12)
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    exState.noInvoice
                        ? '${items.length} item${items.length == 1 ? '' : 's'} · '
                              'Rs. ${exState.returnTotal.toStringAsFixed(0)}'
                        : '$selectedCount of ${items.length} selected',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selectedCount > 0 ? _red : Colors.grey.shade600,
                    ),
                  ),
                ),
                const Spacer(),
                if (returnable.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      final notifier = ref.read(saleExchangeProvider.notifier);
                      if (exState.noInvoice) {
                        // Manual lines hat jati hain (qty 0 par remove).
                        for (final i in [...items]) {
                          notifier.setReturnQuantity(i.key, 0);
                        }
                        return;
                      }
                      for (final i in returnable) {
                        // Select all par pehle se selected lines ki qty na badlo.
                        if (!allSelected && i.quantity > 0) continue;
                        notifier.toggleReturnItem(i.key, !allSelected);
                      }
                    },
                    child: Text(
                      exState.noInvoice || allSelected
                          ? 'Clear all'
                          : 'Select all',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!isMobile)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade200),
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(
                children: [
                  const SizedBox(width: 40),
                  Expanded(flex: 4, child: _th('Product')),
                  Expanded(flex: 2, child: _th('Size · Color')),
                  Expanded(
                    flex: 3,
                    child: _th(exState.noInvoice ? 'Status' : 'Sold'),
                  ),
                  Expanded(
                    flex: 2,
                    child: _th(exState.noInvoice ? 'Return Price' : 'Price'),
                  ),
                  SizedBox(width: 130, child: _th('Return Qty')),
                  SizedBox(
                    width: 90,
                    child: _th('Amount', align: TextAlign.end),
                  ),
                ],
              ),
            ),
          ...items.map((item) => _ReturnItemRow(item: item)),
        ],
      ),
    );
  }
}

BoxDecoration _box() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  border: Border.all(color: Colors.grey.shade200),
);

Widget _th(String t, {TextAlign align = TextAlign.start}) => Text(
  t,
  textAlign: align,
  style: TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: Colors.grey.shade600,
    letterSpacing: 0.3,
  ),
);

class _ReturnItemRow extends ConsumerWidget {
  final ReturnCartItem item;
  const _ReturnItemRow({required this.item});

  /// "Sold" column ka chip / text.
  Widget _status() {
    if (item.isManual) {
      return _chip('No invoice', Colors.deepOrange.shade400);
    }
    if (item.isB1g1) {
      return _chip('Buy 1 Get 1 — not returnable', Colors.orange.shade700);
    }
    if (item.isFromExchange) {
      return _chip(
        'From exchange ${item.sourceLabel ?? ''} · Left ${item.maxQuantity}',
        Colors.blueGrey.shade600,
      );
    }
    if (item.maxQuantity == 0) {
      return _chip('Already returned', Colors.red.shade400);
    }
    if (item.alreadyReturned > 0) {
      return _chip(
        'Sold ${item.soldQuantity} · Left ${item.maxQuantity}',
        Colors.grey.shade700,
      );
    }
    return _chip('Sold ${item.soldQuantity}', Colors.grey.shade700);
  }

  Widget _chip(String t, Color c) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        t,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c),
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(saleExchangeProvider.notifier);
    final selected = item.quantity > 0;
    final disabled = item.maxQuantity <= 0;
    final isMobile = Responsive(context).isMobile;

    final checkbox = Checkbox(
      value: selected,
      activeColor: _red,
      onChanged: disabled
          ? null
          : (v) => notifier.toggleReturnItem(item.key, v ?? false),
    );

    final stepper = QtyStepper(
      value: item.quantity,
      max: item.maxQuantity,
      color: _red,
      onChanged: (v) => notifier.setReturnQuantity(item.key, v),
    );

    // Bina invoice line: wapsi ki qeemat manager likhta hai.
    final priceField = _PriceField(
      key: ValueKey('price-${item.key}'),
      value: item.salePrice,
      onChanged: (v) => notifier.setManualReturnPrice(item.key, v),
    );

    final amount = Text(
      selected ? 'Rs. ${item.lineTotal.toStringAsFixed(0)}' : '—',
      textAlign: TextAlign.end,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: selected ? _red : Colors.grey.shade400,
      ),
    );

    final nameStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: disabled ? Colors.grey.shade400 : Colors.black87,
    );

    return InkWell(
      onTap: disabled
          ? null
          : () => notifier.toggleReturnItem(item.key, !selected),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 14,
          vertical: isMobile ? 8 : 6,
        ),
        decoration: BoxDecoration(
          color: selected ? _red.withValues(alpha: 0.05) : null,
          border: Border(
            top: BorderSide(color: Colors.grey.shade100),
            left: BorderSide(
              color: selected ? _red : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      checkbox,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.productName,
                              style: nameStyle,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.sizeName} · ${item.colorName}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            _status(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      item.isManual
                          ? SizedBox(width: 90, child: priceField)
                          : Text(
                              'Rs. ${item.salePrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ],
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 48, bottom: 4),
                      child: Row(
                        children: [
                          SizedBox(width: 120, child: stepper),
                          const Spacer(),
                          amount,
                        ],
                      ),
                    ),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 40, child: checkbox),
                  Expanded(
                    flex: 4,
                    child: Text(
                      item.productName,
                      style: nameStyle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${item.sizeName} · ${item.colorName}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(flex: 3, child: _status()),
                  Expanded(
                    flex: 2,
                    child: item.isManual
                        ? Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: priceField,
                          )
                        : Text(
                            'Rs. ${item.salePrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  SizedBox(
                    width: 130,
                    child: selected
                        ? Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: stepper,
                          )
                        : const SizedBox(),
                  ),
                  SizedBox(width: 90, child: amount),
                ],
              ),
      ),
    );
  }
}

/// Compact qeemat field (Rs) — sirf bina-invoice lines ke liye.
class _PriceField extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  const _PriceField({super.key, required this.value, required this.onChanged});

  @override
  State<_PriceField> createState() => _PriceFieldState();
}

class _PriceFieldState extends State<_PriceField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.value.toStringAsFixed(0),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    decoration: InputDecoration(
      isDense: true,
      prefixText: 'Rs ',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
    ),
    onChanged: (t) => widget.onChanged(double.tryParse(t) ?? 0),
    // Cap lagne par (article price se zyada) field bhi wahi dikhaye.
    onEditingComplete: () {
      _c.text = widget.value.toStringAsFixed(0);
      FocusScope.of(context).nextFocus();
    },
    onTapOutside: (_) => _c.text = widget.value.toStringAsFixed(0),
  );
}
