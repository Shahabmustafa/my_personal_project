import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/model/sale_return_model.dart';
import '../provider/sale_return_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';

/// Sale Invoice ke [SaleCartTable] jaisa hi hai — return cart ke liye,
/// qty par koi stock-cap nahi.
class SaleReturnCartTable extends ConsumerWidget {
  const SaleReturnCartTable({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(saleReturnProvider).cartItems;

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.assignmentReturnOutlined,
              size: 64,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 12),
            Text(
              'No items to return',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Scan a barcode or select a product to add',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            ),
          ],
        ),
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
    final accent = Colors.red.shade600;

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: accent,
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
              _h('Disc%', flex: 2),
              _h('Net Price', flex: 2),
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
    final notifier = ref.read(saleReturnProvider.notifier);
    final accent = Colors.red.shade600;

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
          _c(item.salePrice.toStringAsFixed(0), flex: 2),
          _c(
            item.discountPct > 0
                ? '${item.discountPct == item.discountPct.roundToDouble() ? item.discountPct.toStringAsFixed(0) : item.discountPct.toStringAsFixed(2)}%'
                : '—',
            flex: 2,
            style: TextStyle(fontSize: 12, color: Colors.orange.shade700),
          ),
          _c(
            item.netPrice.toStringAsFixed(0),
            flex: 2,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.green.shade700,
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: _QtyRowStepper(
                value: item.quantity,
                accentColor: accent,
                onChanged: (v) =>
                    notifier.updateItemQuantity(item.branchStockId, v),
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
                onPressed: () => notifier.removeItem(item.branchStockId),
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

// ── Qty stepper inside row (koi max cap nahi) ────────────────────────────

class _QtyRowStepper extends StatefulWidget {
  final int value;
  final Color accentColor;
  final void Function(int) onChanged;

  const _QtyRowStepper({
    required this.value,
    required this.accentColor,
    required this.onChanged,
  });

  @override
  State<_QtyRowStepper> createState() => _QtyRowStepperState();
}

class _QtyRowStepperState extends State<_QtyRowStepper> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value.toString());
  }

  @override
  void didUpdateWidget(_QtyRowStepper old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _ctrl.text = widget.value.toString();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _commit() {
    final v = int.tryParse(_ctrl.text) ?? widget.value;
    widget.onChanged(v > 0 ? v : 1);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.accentColor;

    return Container(
      height: 34,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: TextField(
        cursorHeight: 16,
        controller: _ctrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
        // Center the text; the theme's focused/enabled borders
        // and fill would otherwise draw a second box inside the container's border.
        textAlignVertical: TextAlignVertical.center,
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.zero,
        ),
        onSubmitted: (_) => _commit(),
        onTapOutside: (_) => _commit(),
      ),
    );
  }
}

// ── Footer ────────────────────────────────────────────────────────────────

class _Footer extends StatelessWidget {
  final List<SaleCartItem> items;
  const _Footer({required this.items});

  @override
  Widget build(BuildContext context) {
    final totalQty = items.fold(0, (s, i) => s + i.quantity);
    final totalAmt = items.fold(0.0, (s, i) => s + i.salePrice * i.quantity);
    final totalDisc = items.fold(
      0.0,
      (s, i) => s + i.discountAmount * i.quantity,
    );
    final net = items.fold(0.0, (s, i) => s + i.lineTotal);
    final accent = Colors.red.shade600;

    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.zero,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        children: [
          const Expanded(
            flex: 10, // 1+3+3+1+2
            child: Text(
              'TOTALS',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              totalAmt.toStringAsFixed(0),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '- ${totalDisc.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 12, color: Colors.orange.shade700),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              net.toStringAsFixed(0),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.green.shade700,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              '$totalQty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: accent,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              net.toStringAsFixed(0),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: accent,
              ),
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
    final notifier = ref.read(saleReturnProvider.notifier);
    final accent = Colors.red.shade600;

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
                      onPressed: () => notifier.removeItem(item.branchStockId),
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
                        _lbl('S.Price', item.salePrice.toStringAsFixed(0)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _QtyRowStepper(
                          value: item.quantity,
                          accentColor: accent,
                          onChanged: (v) => notifier.updateItemQuantity(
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
                            color: accent,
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
