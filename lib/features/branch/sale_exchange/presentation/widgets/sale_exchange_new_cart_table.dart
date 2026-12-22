import 'package:flutter/material.dart';
import 'package:safishoe_app/core/widget/qty_stepper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/sale_exchange_model.dart';
import '../provider/sale_exchange_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';

/// SaleCartTable ka duplicate — new-item side ke liye, state.newCartItems pe.
class SaleExchangeNewCartTable extends ConsumerWidget {
  const SaleExchangeNewCartTable({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(saleExchangeProvider).newCartItems;

    if (items.isEmpty) {
      return LayoutBuilder(
        builder: (ctx, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIcons.shoppingBagOutlined,
                      size: 56,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No new item selected yet',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Scan a barcode or select a product to give the customer',
                      style: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        return constraints.maxWidth > 700
            ? _DesktopTable(items: items)
            : _MobileList(items: items);
      },
    );
  }
}

// ── Desktop table ─────────────────────────────────────────────────────────

class _DesktopTable extends ConsumerWidget {
  final List<SaleCartItem> items;
  const _DesktopTable({required this.items});

  static const _hs = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.zero,
          ),
          child: Row(
            children: [
              _h('#', flex: 1),
              _h('Barcode', flex: 3),
              _h('Article', flex: 3),
              _h('Size', flex: 1),
              _h('Color', flex: 2),
              _h('Category', flex: 2),
              _h('S.Price', flex: 2),
              _h('Stock', flex: 2),
              _h('Qty', flex: 3),
              _h('Total', flex: 2),
              _h('', flex: 1),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) => _CartRow(item: items[i], index: i),
          ),
        ),
        _Footer(items: items),
      ],
    );
  }

  Widget _h(String t, {int flex = 2}) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      child: Text(t, style: _hs),
    ),
  );
}

// ── Cart row ──────────────────────────────────────────────────────────────

class _CartRow extends ConsumerWidget {
  final SaleCartItem item;
  final int index;
  const _CartRow({required this.item, required this.index});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(saleExchangeProvider.notifier);
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      color: index.isEven ? Colors.grey.shade50 : Colors.white,
      child: Row(
        children: [
          _c(
            '${index + 1}',
            flex: 1,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
          _c(
            item.barcode,
            flex: 3,
            style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          ),
          _c(item.productName, flex: 3),
          _c(item.sizeName, flex: 1),
          _c(item.colorName, flex: 2),
          _c(item.categoryName, flex: 2),
          _c(_priceText(item), flex: 2),
          _c(
            '${item.availableStock}',
            flex: 2,
            style: TextStyle(
              fontSize: 12,
              color: item.availableStock <= 0
                  ? Colors.red
                  : Colors.grey.shade600,
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: _QtyRowStepper(
                value: item.quantity,
                maxValue: item.availableStock,
                primaryColor: primary,
                onChanged: (v) =>
                    notifier.updateNewItemQuantity(item.branchStockId, v),
              ),
            ),
          ),
          _c(
            item.lineTotal.toStringAsFixed(0),
            flex: 2,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          Expanded(
            flex: 1,
            child: Center(
              child: IconButton(
                icon: const AppIcon(
                  AppIcons.deleteOutline,
                  size: 17,
                  color: Colors.red,
                ),
                onPressed: () => notifier.removeNewItem(item.branchStockId),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _c(String text, {int flex = 2, TextStyle? style}) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: style ?? const TextStyle(fontSize: 12),
      ),
    ),
  );
}

// ── Qty stepper inside row ────────────────────────────────────────────────

class _QtyRowStepper extends StatelessWidget {
  final int value;
  final int maxValue;
  final Color primaryColor;
  final void Function(int) onChanged;

  const _QtyRowStepper({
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

// ── Footer ────────────────────────────────────────────────────────────────

class _Footer extends StatelessWidget {
  final List<SaleCartItem> items;
  const _Footer({required this.items});

  @override
  Widget build(BuildContext context) {
    final totalQty = items.fold(0, (s, i) => s + i.quantity);
    final totalAmt = items.fold(0.0, (s, i) => s + i.salePrice * i.quantity);
    final net = items.fold(0.0, (s, i) => s + i.lineTotal);
    final primary = Theme.of(context).colorScheme.primary;

    // Header / rows ki tarah har cell par 10px horizontal padding, taake
    // numbers apne columns ke neeche aayein.
    Widget cell(String text, int flex, TextStyle style) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(text, style: style),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        border: const Border(top: BorderSide(color: Color(0xFFE7E9F0))),
        borderRadius: BorderRadius.zero,
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          // # 1 + Barcode 3 + Article 3 + Size 1 + Color 2 + Category 2 = 12
          cell(
            'TOTALS  ·  ${items.length} item${items.length == 1 ? '' : 's'}',
            12,
            const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          cell(
            totalAmt.toStringAsFixed(0),
            2,
            const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
          const Expanded(flex: 2, child: SizedBox()),
          cell(
            '$totalQty pairs',
            3,
            TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: primary,
            ),
          ),
          cell(
            net.toStringAsFixed(0),
            2,
            TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: primary,
            ),
          ),
          const Expanded(flex: 1, child: SizedBox()),
        ],
      ),
    );
  }
}

// ── Mobile list ───────────────────────────────────────────────────────────

class _MobileList extends ConsumerWidget {
  final List<SaleCartItem> items;
  const _MobileList({required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(saleExchangeProvider.notifier);
    final primary = Theme.of(context).colorScheme.primary;

    return ListView.separated(
      padding: const EdgeInsets.all(10),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final item = items[i];
        return Card(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.barcode,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const AppIcon(
                        AppIcons.deleteOutline,
                        color: Colors.red,
                        size: 18,
                      ),
                      onPressed: () =>
                          notifier.removeNewItem(item.branchStockId),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.productName} · ${item.sizeName} · ${item.colorName}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _lbl('S.Price', _priceText(item)),
                        _lbl(
                          'Stock',
                          '${item.availableStock}',
                          color: item.availableStock <= 0
                              ? Colors.red
                              : Colors.grey.shade700,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _QtyRowStepper(
                          value: item.quantity,
                          maxValue: item.availableStock,
                          primaryColor: primary,
                          onChanged: (v) => notifier.updateNewItemQuantity(
                            item.branchStockId,
                            v,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          item.lineTotal.toStringAsFixed(0),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _lbl(String label, String value, {Color? color}) => RichText(
    text: TextSpan(
      style: const TextStyle(fontSize: 12, color: Colors.grey),
      children: [
        TextSpan(text: '$label: '),
        TextSpan(
          text: value,
          style: TextStyle(
            color: color ?? Colors.black87,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

/// Discount ho to net price aur kitna % off.
String _priceText(SaleCartItem item) => item.discountPct > 0
    ? '${item.netPrice.toStringAsFixed(0)} (-${item.discountPct.toStringAsFixed(0)}%)'
    : item.salePrice.toStringAsFixed(0);
