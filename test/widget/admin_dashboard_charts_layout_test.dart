import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safishoe_app/features/superadmin/overview/data/admin_charts.dart';
import 'package:safishoe_app/features/superadmin/overview/presentation/providers/overview_provider.dart';
import 'package:safishoe_app/features/superadmin/overview/presentation/widgets/admin_dashboard_charts.dart';

AdminCharts _fake(int days) {
  final start = DateTime(2026, 11, 10).subtract(Duration(days: days - 1));
  ChartRow r(String n, double a) =>
      ChartRow(name: n, amount: a, profit: a / 3, quantity: a / 100, invoices: 3, stock: 2);
  return AdminCharts(
    daily: [
      for (var i = 0; i < days; i++)
        DailyPoint(
          day: start.add(Duration(days: i)),
          netSale: i.isEven ? 90000.0 + i * 1000 : -2000,
          profit: i * 900.0 - 3000,
          pairs: 20.0 + i,
          discount: 500.0 * i,
          returnAmount: 1000.0 * i,
          exchanges: i % 3.0,
          claims: i % 2.0,
          cashIn: 50000.0,
          cashOut: 4000.0 * (i % 4),
          b1g1Pairs: i % 5.0,
        ),
    ],
    hourly: [for (var h = 0; h < 24; h++) h * 1000.0],
    branches: [
      const BranchSaleRow(id: 'a', name: 'PESHAWAR 1', netSale: 4488557, invoices: 843, pairs: 1155),
      const BranchSaleRow(id: 'b', name: 'MARDAN 1', netSale: 833492, invoices: 180, pairs: 292),
    ],
    topSelling: [r('ABB-307', 40000), r('SOCKS-C1', 20000)],
    topProfit: [r('ABB-307', 40000)],
    byCategory: [r('Male', 100000), r('Female', 50000)],
    byBrand: [r('local', 100000)],
    bySize: [r('1', 100000), r('2', 50000)],
    highSaleLowStock: [r('ch-28', 1300)],
    deadStock: [r('SA-19', 617400)],
    staff: [r('Shahab', 500000)],
    customers: [r('hgf', 50750)],
  );
}

void main() {
  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    for (final days in const [7, 30]) {
      testWidgets('charts render $size days=$days', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              adminChartsProvider.overrideWith((ref, q) async => _fake(q.$2)),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    if (days == 30) const SizedBox.shrink(),
                    const AdminDashboardCharts(),
                  ]),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (days == 30) {
          await tester.tap(find.text('Monthly'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Branch Wise Sale'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('fixed branch hides picker and branch-wise card', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminChartsProvider.overrideWith((ref, q) async => _fake(q.$2)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminDashboardCharts(fixedBranchId: 'a'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Branch Wise Sale'), findsNothing);
    expect(find.text('All Branches'), findsNothing);
    expect(find.text('Sales (Net)'), findsOneWidget);
    expect(find.text('Cash In vs Cash Out'), findsNothing);
    for (final t in ['Profit', 'Profit Margin %', 'Top Profit Articles']) {
      expect(find.text(t), findsNothing, reason: t);
    }
    expect(find.textContaining('Profit Rs'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
