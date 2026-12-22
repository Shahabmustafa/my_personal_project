import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:safishoe_app/core/utils/date_format.dart' as dfmt;
import 'package:safishoe_app/core/widget/dash_charts.dart' show fullNum;
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/widget/refresh_icon_button.dart';

import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../../../branch/sale_invoice/data/model/sale_invoice_model.dart';
import '../../../my_activity/presentation/providers/my_activity_provider.dart';
import '../../../profile/presentation/providers/salesman_profile_provider.dart';

const _muted = Color(0xFF6B7280);
const _border = Color(0xFFDDE0E6);

/// Salesman ka Home tab — upar net salary, neeche uski latest invoices.
class SalesmanOverviewScreen extends ConsumerWidget {
  const SalesmanOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final profile = ref.watch(salesmanProfileProvider);
    final sales = ref.watch(mySalesProvider);

    void reload() {
      ref.invalidate(salesmanProfileProvider);
      ref.invalidate(mySalesProvider);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: RefreshIndicator(
        onRefresh: () async {
          reload();
          await ref.read(mySalesProvider.future);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user?.username ?? '',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    RefreshIconButton(onRefresh: reload),
                  ],
                ),
                const SizedBox(height: 8),
                _SalaryCard(
                  amount: profile.when(
                    loading: () => '...',
                    error: (_, _) => '—',
                    data: (s) =>
                        s == null ? '—' : 'Rs ${fullNum(s.netSalary)}',
                  ),
                  detail: profile.asData?.value == null
                      ? null
                      : 'Salary Rs ${fullNum(profile.asData!.value!.salary)}'
                            '  ·  Commission '
                            '${profile.asData!.value!.commissionPercent.toStringAsFixed(1)}%',
                ),
                const SizedBox(height: 20),
                const Text(
                  'Latest invoices',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                sales.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: AppLoading(),
                  ),
                  error: (e, _) => ErrorView(error: e, onRetry: reload),
                  data: (list) => _Invoices(list.take(20).toList()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SalaryCard extends StatelessWidget {
  final String amount;
  final String? detail;
  const _SalaryCard({required this.amount, this.detail});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightPrimary,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Net Salary',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 8),
            Text(
              detail!,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }
}

class _Invoices extends StatelessWidget {
  final List<SaleInvoiceModel> invoices;
  const _Invoices(this.invoices);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _border),
      ),
      child: invoices.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No invoices yet', style: TextStyle(color: _muted)),
            )
          : Column(
              children: [
                for (var i = 0; i < invoices.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: _border),
                  _row(invoices[i]),
                ],
              ],
            ),
    );
  }

  Widget _row(SaleInvoiceModel s) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.invoiceNumber,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                [
                  dfmt.fmtDateTime(s.createdAt),
                  if ((s.counterName ?? '').isNotEmpty) s.counterName!,
                  if ((s.customerName ?? '').isNotEmpty) s.customerName!,
                ].join('  ·  '),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'Rs ${fullNum(s.totalAmount)}',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
