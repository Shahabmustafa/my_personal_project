import 'package:safishoe_app/features/branch/branch_stock_inventory/presentation/povider/discount_notification_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/features/dashboard/shortcuts_screen.dart';
import 'package:safishoe_app/features/dashboard/sidebar_shell.dart';
import '../auth/presentation/providers/auth_provider.dart';
import '../auth/presentation/screens/login_screen.dart';
import '../branch/assign_stock_to_my_branch/presentation/provider/branch_assign_provider.dart';
import '../branch/assign_stock_to_my_branch/presentation/provider/incoming_assignment_provider.dart';
import '../branch/assign_stock_to_my_branch/presentation/screen/branch_assign_list_screen.dart';
import '../branch/attendance/presentation/screens/my_attendance_screen.dart';
import '../branch/attendance/presentation/screens/staff_attendance_screen.dart';
import '../branch/assign_stock_to_other_branch/presentation/screens/branch_transfer_screen.dart';
import '../branch/branch_cash_counter/presentation/screens/branch_cash_counter_screen.dart';
import '../branch/branch_payment/presentation/screens/branch_payments_history_screen.dart';
import '../branch/branch_stock_inventory/presentation/screen/branch_stock_screen.dart';
import '../branch/branch_stock_inventory/data/datasource/branch_stock_datasource.dart' show BranchStockView;
import '../branch/customer/presentation/screens/customers_screen.dart';
import '../branch/dashboard/presentation/screen/branch_overview_screen.dart';
import '../branch/employee/presentation/screens/branch_employee_screen.dart';
import '../branch/expense/presentation/screen/expense_screen.dart';
import '../branch/reports/presentation/screens/branch_graph_report_screen.dart';
import '../branch/return_stock_to_other_branch/presentation/screens/branch_stock_return_screen.dart';
import '../branch/return_stock_to_other_branch/presentation/screens/incoming_stock_returns_screen.dart';
import '../branch/return_stock_to_other_branch/presentation/providers/branch_stock_return_provider.dart'
    show incomingStockReturnNotifyProvider, incomingStockReturnsProvider;
import 'package:safishoe_app/core/widget/stock_notification.dart';
import '../branch/return_stock_to_warehouse/presentation/screens/branch_warehouse_return_screen.dart';
import '../branch/shared/current_branch_provider.dart';
import '../branch/sale_claim/presentation/screens/sale_claims_screen.dart';
import '../branch/sale_exchange/presentation/screens/sale_exchange_invoice_picker_screen.dart';
import '../branch/sale_invoice/presentation/screens/sale_invoice_screen.dart';
import '../branch/sale_return/presentation/screens/sale_return_screen.dart';
import '../superadmin/employee_salary/presentation/screens/pay_salary_screen.dart';
import '../superadmin/report/presentation/screens/branch_reports_screens.dart';
import '../superadmin/bank/presentation/screens/bank_statement_screen.dart';
import '../superadmin/report/presentation/screens/employee_salary_report_screen.dart';
import '../superadmin/report/presentation/screens/branch_target_report_screen.dart';
import '../superadmin/report/presentation/screens/pair_incentive_report_screen.dart';
import '../superadmin/report/presentation/screens/sale_summary_report_screen.dart';

import 'package:safishoe_app/core/constants/app_icons.dart';
// Roles: cashier, manager (salesman ke liye alag SalesmanDashboard hai)

class BranchDashboard extends ConsumerStatefulWidget {
  const BranchDashboard({super.key});

  @override
  ConsumerState<BranchDashboard> createState() => _BranchDashboardState();
}

class _BranchDashboardState extends ConsumerState<BranchDashboard> {
  int _index = 0;

  static const _navItems = [
    SidebarItem(
      icon: AppIcons.dashboardOutlined,
      label: 'Dashboard',
      shortcut: '0',
    ),
    SidebarItem(
      icon: AppIcons.badgeOutlined,
      label: 'Employees',
      shortcut: 'M',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Customers',
      shortcut: 'C',
    ),
    SidebarItem(
      icon: AppIcons.shoppingCartCheckoutOutlined,
      label: 'Sale Invoice',
      shortcut: 'S',
      group: 'Sales',
    ),
    SidebarItem(
      icon: AppIcons.assignmentReturnOutlined,
      label: 'Sale Return',
      shortcut: 'R',
      group: 'Sales',
    ),
    SidebarItem(
      icon: AppIcons.swapHorizOutlined,
      label: 'Sale Exchange',
      shortcut: 'X',
      group: 'Sales',
    ),
    SidebarItem(
      icon: AppIcons.warningAmberOutlined,
      label: 'Sale Claim',
      shortcut: 'L',
      group: 'Sales',
    ),
    SidebarItem(
      icon: AppIcons.pointOfSaleOutlined,
      label: 'Cash Counter',
      shortcut: 'K',
    ),
    SidebarItem(
      icon: AppIcons.receiptLongOutlined,
      label: 'Bank Statement',
      shortcut: 'B',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Assign Stock My Branch',
      shortcut: 'A',
      group: 'Assign Stock',
    ),
    SidebarItem(
      icon: AppIcons.compareArrowsOutlined,
      label: 'Assign Stock to Other Branch',
      shortcut: 'T',
      group: 'Assign Stock',
    ),
    SidebarItem(
      icon: AppIcons.assignmentReturnOutlined,
      label: 'Return to Other Branch',
      shortcut: 'O',
      group: 'Stock Returns',
    ),
    SidebarItem(
      icon: AppIcons.moveToInboxOutlined,
      label: 'Incoming Stock Returns',
      shortcut: 'I',
      group: 'Stock Returns',
    ),
    SidebarItem(
      icon: AppIcons.warehouseOutlined,
      label: 'Return to Admin',
      shortcut: 'U',
      group: 'Stock Returns',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Stock Inventory',
      shortcut: 'V',
      group: 'Branch Stock',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Buy 1 Get 1 Stock',
      shortcut: 'Shift+V',
      group: 'Branch Stock',
    ),
    SidebarItem(
      icon: AppIcons.percentOutlined,
      label: 'Discount Stock',
      shortcut: 'Shift+D',
      group: 'Branch Stock',
    ),
    SidebarItem(
      icon: AppIcons.paymentsOutlined,
      label: 'Branch Payments',
      shortcut: 'P',
    ),
    SidebarItem(
      icon: AppIcons.receiptLongOutlined,
      label: 'Expense',
      shortcut: 'N',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Salary & Advance',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Sale Summary',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Salesman Sale Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Daily Sale Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.accessTimeOutlined,
      label: 'Hourly Sale Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.trendingUpOutlined,
      label: 'Top Selling Articles',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Category Wise Sale',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Brand Wise Sale',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Size Wise Sale',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.errorOutline,
      label: 'Stock Alert Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.badgeOutlined,
      label: 'Staff Wise Sale',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.peopleOutline,
      label: 'Top Customers',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.paymentsOutlined,
      label: 'Cash Counter Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.percentOutlined,
      label: 'Discount Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Buy 1 Get 1 Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.shoppingCartCheckoutOutlined,
      label: 'Expense Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.peopleOutline,
      label: 'Customer Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.errorOutline,
      label: 'Sale Claim Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Stock Assign Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.inventory2Outlined,
      label: 'Stock Return Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Stock Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Branch Payments Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.badgeOutlined,
      label: 'Employee Salary Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.accessTimeOutlined,
      label: 'My Attendance',
      shortcut: 'W',
      group: 'Attendance',
    ),
    SidebarItem(
      icon: AppIcons.peopleOutline,
      label: 'Staff Attendance',
      shortcut: 'Shift+W',
      group: 'Attendance',
    ),
    SidebarItem(
      icon: AppIcons.flagOutlined,
      label: 'My Target',
      group: 'Target',
    ),
    SidebarItem(
      icon: AppIcons.currencyRupeeOutlined,
      label: 'Pair Incentive',
      shortcut: 'Shift+N',
      group: 'Target',
    ),
  ];

  static const _assignLabel = 'Assign Stock My Branch';
  static const _incomingReturnsLabel = 'Incoming Stock Returns';

  void _showAssignmentNotification(
    BuildContext context,
    String number,
    int assignIndex,
  ) {
    showStockNotification(
      context,
      title: 'New stock assigned',
      subtitle: number.isEmpty ? '' : 'Assignment $number — accept or reject',
      onView: assignIndex < 0 ? null : () => setState(() => _index = assignIndex),
    );
  }

  /// Sirf manager (aur supervisor) poori branch ki attendance dekhta hai.
  static const _managerOnly = {
    'Salary & Advance',
    'Staff Attendance',
    'Pair Incentive',
    'Employee Salary Report',
  };

  static const _shortcutsItem = SidebarItem(
    icon: AppIcons.infoOutline,
    label: 'Keyboard Shortcuts',
    shortcut: 'Shift+H',
  );

  static const _pages = [
    BranchOverviewScreen(),
    BranchEmployeeScreen(),
    CustomersScreen(),
    SaleInvoiceScreen(),
    SaleReturnScreen(),
    SaleExchangeInvoicePickerScreen(),
    SaleClaimsScreen(),
    BranchCashCounterScreen(),
    BankStatementScreen(restrictToOwnBranch: true),
    BranchAssignListScreen(),
    BranchTransferScreen(),
    BranchStockReturnScreen(),
    IncomingStockReturnsScreen(),
    BranchWarehouseReturnScreen(),
    BranchStockScreen(key: ValueKey('stock-all')),
    BranchStockScreen(key: ValueKey('stock-b1g1'), view: BranchStockView.b1g1),
    BranchStockScreen(key: ValueKey('stock-discount'), view: BranchStockView.discount),
    BranchPaymentsHistoryScreen(),
    ExpenseScreen(),
    PaySalaryScreen(branchMode: true),
    SaleSummaryReportScreen(restrictToOwnBranch: true),
    SaleSummaryReportScreen(restrictToOwnBranch: true, salesmanMode: true),
    BranchGraphReportScreen(report: BranchGraphReport.dailySale),
    BranchGraphReportScreen(report: BranchGraphReport.hourlySale),
    BranchGraphReportScreen(report: BranchGraphReport.topArticles),
    BranchGraphReportScreen(report: BranchGraphReport.category),
    BranchGraphReportScreen(report: BranchGraphReport.brand),
    BranchGraphReportScreen(report: BranchGraphReport.size),
    BranchGraphReportScreen(report: BranchGraphReport.stockAlert),
    BranchGraphReportScreen(report: BranchGraphReport.staff),
    BranchGraphReportScreen(report: BranchGraphReport.customers),
    CashCounterReportScreen(restrictToOwnBranch: true),
    DiscountReportScreen(restrictToOwnBranch: true),
    B1g1ReportScreen(restrictToOwnBranch: true),
    ExpenseReportScreen(restrictToOwnBranch: true),
    CustomerReportScreen(restrictToOwnBranch: true),
    SaleClaimReportScreen(restrictToOwnBranch: true),
    StockAssignReportScreen(restrictToOwnBranch: true),
    StockReturnReportScreen(restrictToOwnBranch: true),
    StockReportScreen(restrictToOwnBranch: true),
    BranchPaymentReportScreen(restrictToOwnBranch: true),
    EmployeeSalaryReportScreen(restrictToOwnBranch: true),
    MyAttendanceScreen(),
    StaffAttendanceScreen(),
    BranchTargetReportScreen(restrictToOwnBranch: true),
    PairIncentiveReportScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final canSeeStaff = user != null && (user.isManager || user.isSupervisor);
    final visible = [
      for (var i = 0; i < _navItems.length; i++)
        if (canSeeStaff || !_managerOnly.contains(_navItems[i].label)) i,
    ];
    final assignIndex = visible.indexWhere(
      (i) => _navItems[i].label == _assignLabel,
    );

    // Realtime — naya stock assign hote hi notification.
    ref.listen(incomingAssignmentProvider, (_, next) {
      final number = next.value;
      if (number == null) return;
      _showAssignmentNotification(context, number, assignIndex);
    });

    // Realtime — head office ne kisi article par discount lagaya / hataya.
    final discountIndex = visible.indexWhere(
      (i) => _navItems[i].label == 'Discount Stock',
    );
    ref.listen(discountNotificationProvider, (_, next) {
      final message = next.value?.message;
      if (message == null || message.isEmpty) return;
      showStockNotification(
        context,
        title: 'Discount updated',
        subtitle: message,
        icon: Icons.local_offer_outlined,
        onView: discountIndex < 0
            ? null
            : () => setState(() => _index = discountIndex),
      );
    });

    // Accept/reject ka intezar karne wale assignments — sidebar badge.
    final pendingAssignments = ref
        .watch(branchAssignProvider)
        .assignments
        .where((a) => a.status == 'pending')
        .length;

    // Doosri branch ke return — notification + sidebar badge.
    final incomingIndex = visible.indexWhere(
      (i) => _navItems[i].label == _incomingReturnsLabel,
    );
    ref.listen(incomingStockReturnNotifyProvider, (_, next) {
      final number = next.value;
      if (number == null) return;
      showStockNotification(
        context,
        title: 'Stock returned to you',
        subtitle: number.isEmpty
            ? 'Accept or reject'
            : 'Return $number — accept or reject',
        icon: Icons.assignment_return_outlined,
        onView: incomingIndex < 0
            ? null
            : () => setState(() => _index = incomingIndex),
      );
    });
    final pendingReturns =
        ref
            .watch(incomingStockReturnsProvider)
            .value
            ?.where((r) => r.status == 'pending')
            .length ??
        0;

    final withBadge = {
      for (final i in visible)
        i: _navItems[i].label == _assignLabel
            ? _navItems[i].withBadge(pendingAssignments)
            : _navItems[i].label == _incomingReturnsLabel
            ? _navItems[i].withBadge(pendingReturns)
            : _navItems[i],
    };
    // "Reports" group Keyboard Shortcuts ke neeche, sidebar ke aakhir mein.
    final mainIdx = [
      for (final i in visible)
        if (_navItems[i].group != 'Reports') i,
    ];
    final reportIdx = [
      for (final i in visible)
        if (_navItems[i].group == 'Reports') i,
    ];
    return SidebarShell(
      navItems: [
        for (final i in mainIdx) withBadge[i]!,
        _shortcutsItem,
        for (final i in reportIdx) withBadge[i]!,
      ],
      pages: [
        for (final i in mainIdx) _pages[i],
        ShortcutsScreen(
          items: [
            for (final i in [...mainIdx, ...reportIdx]) withBadge[i]!,
          ],
        ),
        for (final i in reportIdx) _pages[i],
      ],
      selectedIndex: _index,
      userName: user?.username ?? '',
      userRole: user?.roleDisplayName ?? '',
      headerSubtitle: ref.watch(currentBranchNameProvider).asData?.value,
      onSelect: (i) => setState(() => _index = i),
      onLogout: () async {
        await ref.read(authProvider.notifier).logout();
        if (context.mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          );
        }
      },
    );
  }
}
