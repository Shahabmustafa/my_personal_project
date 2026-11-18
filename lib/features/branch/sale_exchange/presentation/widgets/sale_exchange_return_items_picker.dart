import 'package:flutter/material.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/sale_exchange_model.dart';
import '../provider/sale_exchange_provider.dart';

/// Selected invoice ki lines dikhata hai — har line par checkbox + qty
/// stepper (max = us line ki original sold quantity). Cashier jo lines
/// opt-in karega wahi customer se wapas li ja rahi hain.
class SaleExchangeReturnItemsPicker extends ConsumerWidget {
  const SaleExchangeReturnItemsPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(saleExchangeProvider).returnCartItems;
    final primary = Theme.of(context).colorScheme.primary;
    final isMobile = Responsive(context).isMobile;
    final returnable = items.where((i) => i.maxQuantity > 0).toList();
    final selectedCount = items.where((i) => i.quantity > 0).length;
    final allSelected =
        returnable.isNotEmpty && returnable.every((i) => i.quantity > 0);

    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        child: Text('This invoice has no items', style: TextStyle(color: Colors.grey.shade500)),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
            child: Row(
              children: [
                Icon(Icons.undo, size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text('Items being returned',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.grey.shade700)),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: selectedCount > 0
                        ? primary.withValues(alpha: 0.12)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$selectedCount selected',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selectedCount > 0
                              ? primary
                              : Colors.grey.shade600)),
                ),
                const Spacer(),
                if (returnable.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      final notifier = ref.read(saleExchangeProvider.notifier);
                      for (final i in returnable) {
                        // Select all par pehle se selected lines ki qty na badlo.
                        if (!allSelected && i.quantity > 0) continue;
                        notifier.toggleReturnItem(
                            i.key, !allSelected);
                      }
                    },
                    child: Text(allSelected ? 'Clear all' : 'Select all',
                        style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          if (!isMobile)
            Container(
              color: const Color(0xFFF7F8FC),
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Row(
                children: [
                  const SizedBox(width: 36),
                  Expanded(flex: 3, child: _th('Product')),
                  Expanded(flex: 2, child: _th('Size · Color')),
                  Expanded(flex: 2, child: _th('Sold')),
                  Expanded(flex: 2, child: _th('Price')),
                  SizedBox(width: 120, child: _th('Return Qty')),
                  SizedBox(
                      width: 80,
                      child: _th('Amount', align: TextAlign.end)),
                ],
              ),
            ),
          ...items.map((item) => _ReturnItemRow(item: item, primary: primary)),
        ],
      ),
    );
  }
}

Widget _th(String t, {TextAlign align = TextAlign.start}) => Text(
      t,
      textAlign: align,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: Colors.grey.shade600,
      ),
    );

class _ReturnItemRow extends ConsumerWidget {
  final ReturnCartItem item;
  final Color primary;
  const _ReturnItemRow({required this.item, required this.primary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(saleExchangeProvider.notifier);
    final selected = item.quantity > 0;
    final isMobile = Responsive(context).isMobile;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? primary.withValues(alpha: 0.05) : null,
        border: Border(top: BorderSide(color: Colors.grey.shade100)),
      ),
      child: isMobile
 ? Column(
 crossAxisAlignment: CrossAxisAlignment.start,
 children: [
 Row(
 crossAxisAlignment: CrossAxisAlignment.start,
 children: [
 Checkbox(
            value: selected,
            onChanged: item.maxQuantity > 0
                ? (v) => notifier.toggleReturnItem(item.key, v ?? false)
                : null,
          ),
 Expanded(
 child: Padding(
 padding: const EdgeInsets.only(top: 12),
 child: Column(
 crossAxisAlignment: CrossAxisAlignment.start,
 children: [
 Text(item.productName,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis),
 const SizedBox(height: 2),
 Text('${item.sizeName} · ${item.colorName}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                overflow: TextOverflow.ellipsis),
 const SizedBox(height: 2),
 Text(
                item.isB1g1
                    ? 'Buy 1 Get 1 — not returnable'
                    : item.isFromExchange
                        ? 'Received in exchange ${item.sourceLabel ?? ''} · '
                            'Left: ${item.maxQuantity}'
                        : item.alreadyReturned > 0
                            ? 'Sold: ${item.soldQuantity} · Left: ${item.maxQuantity}'
                            : 'Sold: ${item.soldQuantity}',
                style: TextStyle(
                    fontSize: 12,
                    color: item.maxQuantity == 0
                        ? Colors.red.shade400
                        : Colors.grey.shade600)),
 ],
 ),
 ),
 ),
 const SizedBox(width: 8),
 Padding(
 padding: const EdgeInsets.only(top: 12),
 child: Text('Rs. ${item.salePrice.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
 ),
 ],
 ),
 if (selected)
 Padding(
 padding: const EdgeInsets.only(left: 48, bottom: 6),
 child: Row(
 children: [
 SizedBox(width: 120, child: selected
                ? _QtyStepper(
                    value: item.quantity,
                    maxValue: item.maxQuantity,
                    primaryColor: primary,
                    onChanged: (v) => notifier.setReturnQuantity(item.key, v),
                  )
                : const SizedBox()),
 const Spacer(),
 Text(
              selected ? 'Rs. ${item.lineTotal.toStringAsFixed(0)}' : '—',
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.red.shade700 : Colors.grey.shade400),
            ),
 ],
 ),
 ),
 ],
 )
 : Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: item.maxQuantity > 0
                ? (v) => notifier.toggleReturnItem(item.key, v ?? false)
                : null,
          ),
          Expanded(
            flex: 3,
            child: Text(item.productName,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 2,
            child: Text('${item.sizeName} · ${item.colorName}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            flex: 2,
            child: Text(
                item.isB1g1
                    ? 'Buy 1 Get 1 — not returnable'
                    : item.isFromExchange
                        ? 'Received in exchange ${item.sourceLabel ?? ''} · '
                            'Left: ${item.maxQuantity}'
                        : item.alreadyReturned > 0
                            ? 'Sold: ${item.soldQuantity} · Left: ${item.maxQuantity}'
                            : 'Sold: ${item.soldQuantity}',
                style: TextStyle(
                    fontSize: 12,
                    color: item.maxQuantity == 0
                        ? Colors.red.shade400
                        : Colors.grey.shade600)),
          ),
          Expanded(
            flex: 2,
            child: Text('Rs. ${item.salePrice.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          SizedBox(
            width: 120,
            child: selected
                ? _QtyStepper(
                    value: item.quantity,
                    maxValue: item.maxQuantity,
                    primaryColor: primary,
                    onChanged: (v) => notifier.setReturnQuantity(item.key, v),
                  )
                : const SizedBox(),
          ),
          SizedBox(
            width: 80,
            child: Text(
              selected ? 'Rs. ${item.lineTotal.toStringAsFixed(0)}' : '—',
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.red.shade700 : Colors.grey.shade400),
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  final int value;
  final int maxValue;
  final Color primaryColor;
  final void Function(int) onChanged;

  const _QtyStepper({
    required this.value,
    required this.maxValue,
    required this.primaryColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => QtyStepper(
        value: value,
        max: maxValue,
        color: primaryColor,
        onChanged: onChanged,
      );
}
