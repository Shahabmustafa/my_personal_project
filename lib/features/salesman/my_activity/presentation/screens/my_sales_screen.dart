import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../branch/sale_invoice/data/model/sale_invoice_model.dart';
import '../../../profile/presentation/providers/salesman_profile_provider.dart';
import '../providers/date_in_range.dart';
import '../providers/my_activity_provider.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

const _muted = Color(0xFF6B7280);
const _border = Color(0xFFDDE0E6);
const _earn = Color(0xFF15803D);

/// Logged-in salesman ki apni sale invoices — read-only history, "New Sale"
/// nav item se hi nayi invoice banti hai.
class MySalesScreen extends ConsumerWidget {
  /// Diya ho to sirf in tareekhon ka data.
  final DateTimeRange? range;

  const MySalesScreen({super.key, this.range});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesAsync = ref.watch(mySalesProvider);

    void reload() {
      ref.invalidate(salesmanProfileProvider);
      ref.invalidate(mySalesProvider);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        title: const Text('My Sales'),
        actions: [
          RefreshIconButton(onRefresh: reload),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          reload();
          await ref.read(mySalesProvider.future);
        },
        child: salesAsync.when(
          loading: () => const AppLoading(),
          error: (e, _) => ListView(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 80),
                child: Center(child: ErrorView(error: e, onRetry: reload)),
              ),
            ],
          ),
          data: (all) {
            final sales = [
              for (final i in all)
                if (dateInRange(i.createdAt, range)) i,
            ];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    _Summary(sales: sales),
                    if (sales.isEmpty)
                      const _EmptyState(
                        icon: AppIcons.receiptLongOutlined,
                        text: 'No sales yet',
                      )
                    else
                      for (final day in _byDay(sales).entries)
                        _DayGroup(date: day.key, sales: day.value),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Tareekh ke hisaab se group — list ki tarteeb (latest pehle) wahi rehti hai.
  Map<String, List<SaleInvoiceModel>> _byDay(List<SaleInvoiceModel> sales) {
    final days = <String, List<SaleInvoiceModel>>{};
    for (final s in sales) {
      (days[dfmt.fmtDateOnly(s.createdAt)] ??= []).add(s);
    }
    return days;
  }
}

class _Summary extends StatelessWidget {
  final List<SaleInvoiceModel> sales;
  const _Summary({required this.sales});

  @override
  Widget build(BuildContext context) {
    final total = sales.fold<double>(0, (s, i) => s + i.totalAmount);
    final commission = sales.fold<double>(
      0,
      (s, i) => s + i.salesmanCommissionAmount,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stat(context, 'Total Sales', 'Rs ${fullNum(total)}', size: 26),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _stat(context, 'Invoices', '${sales.length}')),
              Expanded(
                child: _stat(
                  context,
                  'My Commission',
                  'Rs ${fullNum(commission)}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context,
    String label,
    String value, {
    double size = 16,
  }) {
    final color = Theme.of(context).colorScheme.onPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: color.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String icon;
  final String text;
  const _EmptyState({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          AppIcon(icon, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: _muted, fontSize: 14)),
        ],
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  final String date;
  final List<SaleInvoiceModel> sales;
  const _DayGroup({required this.date, required this.sales});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 18, 2, 6),
          child: Text(
            date,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _muted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < sales.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: _border),
                _line(sales[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _line(SaleInvoiceModel s) {
    // "03/11/2026 10:25 PM" mein se sirf time — tareekh group header mein hai.
    final time = dfmt.fmtDateTime(s.createdAt).substring(11);
    final customer = s.customerName ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.invoiceNumber,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    time,
                    if ((s.counterName ?? '').isNotEmpty) s.counterName!,
                    if (customer.isNotEmpty) customer,
                  ].join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Rs ${fullNum(s.totalAmount)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Commission Rs ${fullNum(s.salesmanCommissionAmount)}',
                style: const TextStyle(fontSize: 12, color: _earn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
