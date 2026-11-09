import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safishoe_app/features/superadmin/overview/data/admin_charts.dart';
import 'package:safishoe_app/features/superadmin/overview/presentation/providers/overview_provider.dart';
import 'package:safishoe_app/features/superadmin/overview/data/overview_datasource.dart';
import 'package:safishoe_app/features/superadmin/overview/presentation/screens/overview_screen.dart';
import 'package:safishoe_app/features/superadmin/overview/presentation/widgets/admin_dashboard_charts.dart';

Map<String, dynamic> _day(String d, num sale, num profit, num pairs) => {
  'day': d, 'net_sale': sale, 'profit': profit, 'pairs': pairs, 'b1g1_pairs': 0,
  'discount': 0, 'invoices': pairs, 'return_amount': 0, 'returns': 0,
  'exchanges': 0, 'claims': 0, 'cash_in': sale, 'cash_out': 0,
};

final _json = <String, dynamic>{
  'days': 7,
  'daily': [
    _day('2026-11-03', 28355.20, 10510.20, 8),
    for (var i = 4; i <= 6; i++) _day('2026-11-0$i', 0, 0, 0),
    _day('2026-11-07', 5500.00, 1500.00, 1),
    _day('2026-11-08', 0, 0, 0),
    _day('2026-11-09', 0, 0, 0),
  ],
  'hourly': [for (var h = 0; h < 24; h++) {'hour': h, 'amount': h == 7 ? 12500 : (h == 22 ? 16245 : 0)}],
  'branch_wise': [
    {'branch_id': 'a', 'name': 'BANK ROAD', 'net_sale': 22360.0, 'invoices': 2, 'pairs': 3},
    {'branch_id': 'b', 'name': 'GHAJO KHAN ROAD MARDAN', 'net_sale': 0, 'invoices': 0, 'pairs': 0},
  ],
  'top_selling': [{'name': 'ss-135', 'quantity': 4, 'amount': 22000.00}],
  'top_profit': [{'name': 'ss-135', 'profit': 6000.00, 'quantity': 4}],
  'by_category': [{'name': 'Male', 'amount': 31700.00, 'profit': 10500.00, 'quantity': 6}],
  'by_brand': [{'name': 'starlet', 'amount': 25500.00, 'profit': 6500.00, 'quantity': 5}],
  'by_size': [{'name': '9', 'quantity': 3, 'amount': 5900.00}],
  'high_sale_low_stock': [],
  'dead_stock': [{'name': 'CH-DI-0028', 'value': 1302000.00, 'stock': 434}],
  'staff_wise': [{'name': 'Shahab Mustafa', 'amount': 18000.00, 'invoices': 2}],
  'top_customers': [],
};

void main() {
  for (final w in const [280.0, 320.0, 360.0, 420.0, 600.0, 760.0, 900.0, 1000.0, 1180.0, 1500.0]) {
    testWidgets('real data width $w', (tester) async {
      tester.view.physicalSize = Size(w, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          adminChartsProvider.overrideWith((ref, q) async => AdminCharts.fromJson(_json)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: AdminDashboardCharts(),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final w in const [900.0, 1190.0, 1440.0, 1900.0]) {
    testWidgets('full overview screen width $w', (tester) async {
      tester.view.physicalSize = Size(w, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          adminChartsProvider.overrideWith((ref, q) async => AdminCharts.fromJson(_json)),
          overviewStatsProvider.overrideWith((ref) async => const OverviewStats(
            totalArticles: 1387, totalBranches: 13, totalWarehouses: 2,
            todayProfit: 0, todaySale: 0, todayExpense: 0,
            todaySaleByBranch: [
              BranchSaleToday(branchId: 'a', branchName: 'PESHAWAR 1', amount: 0, invoiceCount: 0),
              BranchSaleToday(branchId: 'b', branchName: 'GHAJO KHAN ROAD MARDAN', amount: 0, invoiceCount: 0),
            ],
          )),
        ],
        child: const MaterialApp(home: OverviewScreen()),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
