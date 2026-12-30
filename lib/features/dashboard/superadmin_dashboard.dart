import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/features/dashboard/shortcuts_screen.dart';
import 'package:safishoe_app/features/dashboard/sidebar_shell.dart';
import 'package:safishoe_app/features/superadmin/bank/presentation/screens/bank_entries_screen.dart';
import 'package:safishoe_app/features/superadmin/bank/presentation/screens/bank_statement_screen.dart';
import 'package:safishoe_app/features/superadmin/bank/presentation/screens/bank_heads_screen.dart';
import '../auth/presentation/providers/auth_provider.dart';
import '../auth/presentation/screens/login_screen.dart';
import '../branch/sale_claim/presentation/providers/sale_claim_provider.dart'
    show incomingSaleClaimsProvider, incomingSaleClaimNotifyProvider;
import '../superadmin/sale_claims/presentation/screens/incoming_sale_claims_screen.dart';
import '../superadmin/branch/presentation/screens/branches_screen.dart';
import '../superadmin/branch_target/presentation/screens/branch_target_screen.dart';
import '../superadmin/discount/presentation/screens/branch_invoice_discount_screen.dart';
import '../superadmin/discount/presentation/screens/sale_discount_tiers_screen.dart';
import '../superadmin/discount/presentation/screens/b1g1_offers_screen.dart';
import '../superadmin/head_office/presentation/screens/head_office_screen.dart';
import '../superadmin/head_office_cash_counter/presentation/screens/head_office_cash_counter_screen.dart';
import '../superadmin/expense/presentation/screens/superadmin_expense_screen.dart';
import '../superadmin/incoming_branch_returns/presentation/screens/incoming_branch_returns_screen.dart';
import '../superadmin/incoming_branch_returns/presentation/providers/incoming_branch_return_provider.dart'
    show incomingBranchReturnNotifyProvider, incomingBranchReturnsProvider;
import 'package:safishoe_app/core/widget/stock_notification.dart';
import '../superadmin/branch_payments/presentation/screens/branch_payments_screen.dart';
import '../superadmin/printer/presentation/screens/assign_printer_screen.dart';
import '../superadmin/barcode_sticker/presentation/barcode_sticker_screen.dart';
import '../superadmin/employee_salary/presentation/screens/employee_salary_screen.dart';
import '../superadmin/employee_salary/presentation/screens/pay_salary_screen.dart';
import '../superadmin/report/presentation/screens/branch_target_report_screen.dart';
import '../superadmin/report/presentation/screens/branch_reports_screens.dart';
import '../superadmin/report/presentation/screens/pair_incentive_report_screen.dart';
import '../superadmin/report/presentation/screens/employee_salary_report_screen.dart';
import '../branch/attendance/presentation/screens/staff_attendance_screen.dart';
import '../branch/reports/presentation/screens/branch_graph_report_screen.dart';
import '../superadmin/report/presentation/screens/sale_summary_report_screen.dart';
import '../superadmin/report/presentation/screens/profit_loss_report_screen.dart';
import '../superadmin/report/presentation/screens/zakat_report_screen.dart';
import '../catalog/company/presentation/screens/companies_screen.dart';
import '../user/presentation/screens/users_screen.dart';
import '../catalog/product/presentation/screens/products_screen.dart';
import '../catalog/size/presentation/screens/sizes_screen.dart';
import '../catalog/color/presentation/screens/colors_screen.dart';
import '../catalog/brand/presentation/screens/brands_screen.dart';
import '../catalog/category/presentation/screens/categorys_screen.dart';
import '../catalog/type/presentation/screens/types_screen.dart';
import '../superadmin/head_office_stock/presentation/screens/head_office_stock_screen.dart';
import '../branch/branch_stock_inventory/presentation/screen/branch_stock_screen.dart';
import '../superadmin/head_office_assign_stock/presentation/screens/ho_assign_stock_screen.dart';
import '../superadmin/head_office_assign_stock/presentation/screens/ho_assign_stock_list_screen.dart';
import '../superadmin/overview/presentation/screens/overview_screen.dart';
import '../superadmin/head_office_purchase/presentation/screens/purchase_invoice_screen.dart';
import '../superadmin/head_office_purchase/presentation/screens/purchase_return_screen.dart';
import '../superadmin/company_payment/presentation/screens/company_payment_screen.dart';

import '../superadmin/report/presentation/screens/purchase_summary_report_screen.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
// Roles: superadmin, admin

class SuperAdminDashboard extends ConsumerStatefulWidget {
  const SuperAdminDashboard({super.key});

  @override
  ConsumerState<SuperAdminDashboard> createState() =>
      _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends ConsumerState<SuperAdminDashboard> {
  int _index = 0;

  static const _navItems = [
    SidebarItem(
      icon: AppIcons.dashboardOutlined,
      label: 'Dashboard',
      shortcut: '0',
    ),
    SidebarItem(
      icon: AppIcons.businessOutlined,
      label: 'Head Office',
      shortcut: 'H',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Branches',
      shortcut: 'B',
    ),
    SidebarItem(icon: AppIcons.peopleOutline, label: 'Users', shortcut: 'U'),
    SidebarItem(
      icon: AppIcons.inventory2Outlined,
      label: 'Products',
      shortcut: 'P',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.formatSizeOutlined,
      label: 'Sizes',
      shortcut: 'Z',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.colorLensOutlined,
      label: 'Colors',
      shortcut: 'C',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.brandingWatermarkOutlined,
      label: 'Brands',
      shortcut: 'Shift+B',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.categoryOutlined,
      label: 'Categories',
      shortcut: 'G',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.styleOutlined,
      label: 'Types',
      shortcut: 'Y',
      group: 'Catalog',
    ),
    SidebarItem(
      icon: AppIcons.warehouseOutlined,
      label: 'Stock Inventory',
      shortcut: 'V',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'All Branch Stock',
      shortcut: 'Shift+V',
    ),
    SidebarItem(
      icon: AppIcons.receiptLongOutlined,
      label: 'Purchase Invoice',
      shortcut: 'I',
      group: 'Purchase',
    ),
    SidebarItem(
      icon: AppIcons.assignmentReturnOutlined,
      label: 'Purchase Return',
      shortcut: 'R',
      group: 'Purchase',
    ),
    SidebarItem(
      icon: AppIcons.storefrontOutlined,
      label: 'Company',
      shortcut: 'O',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Company Payment',
      shortcut: 'Shift+C',
    ),
    SidebarItem(
      icon: AppIcons.savingsOutlined,
      label: 'Head Office Cash Counter',
      shortcut: 'K',
    ),
    SidebarItem(
      icon: AppIcons.businessOutlined,
      label: 'Head Office Expense',
      shortcut: 'X',
      group: 'Expense',
    ),
    SidebarItem(
      icon: AppIcons.apartmentOutlined,
      label: 'Branch Expense',
      shortcut: 'Shift+X',
      group: 'Expense',
    ),
    SidebarItem(
      icon: AppIcons.paymentsOutlined,
      label: 'Branch Payments',
      shortcut: 'Shift+P',
    ),
    SidebarItem(
      icon: AppIcons.localShippingOutlined,
      label: 'Assign Stock To Branch',
      shortcut: 'A',
      group: 'Assign Stock',
    ),
    SidebarItem(
      icon: AppIcons.history,
      label: 'Assign Stock by Admin',
      shortcut: 'Shift+A',
      group: 'Assign Stock',
    ),
    SidebarItem(
      icon: AppIcons.history,
      label: 'Assign Stock by Branch',
      shortcut: 'T',
      group: 'Assign Stock',
    ),
    SidebarItem(
      icon: AppIcons.moveToInboxOutlined,
      label: 'Incoming Branch Returns',
      shortcut: 'Shift+I',
      group: 'Returns & Claims',
    ),
    SidebarItem(
      icon: AppIcons.warningAmberOutlined,
      label: 'Branch Sale Claims',
      shortcut: 'L',
      group: 'Returns & Claims',
    ),
    SidebarItem(
      icon: AppIcons.percentOutlined,
      label: 'Branch Invoice Discount',
      shortcut: 'J',
      group: 'Discount',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Sale Discount Tiers',
      shortcut: 'Shift+J',
      group: 'Discount',
    ),
    SidebarItem(
      icon: AppIcons.sellOutlined,
      label: 'Buy 1 Get 1',
      shortcut: '1',
      group: 'Discount',
    ),
    SidebarItem(
      icon: AppIcons.flagOutlined,
      label: 'Branch Target',
      shortcut: 'Q',
      group: 'Target',
    ),
    SidebarItem(
      icon: AppIcons.currencyRupeeOutlined,
      label: 'Pair Incentive',
      shortcut: 'Shift+N',
      group: 'Target',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceOutlined,
      label: 'Bank Head',
      shortcut: '2',
      group: 'Bank',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Bank Entry',
      shortcut: '3',
      group: 'Bank',
    ),
    SidebarItem(
      icon: AppIcons.receiptLongOutlined,
      label: 'Bank Statement',
      shortcut: 'Shift+K',
      group: 'Bank',
    ),
    SidebarItem(
      icon: AppIcons.localPrintshopOutlined,
      label: 'Assign Print',
      shortcut: '4',
      group: 'Printer',
    ),
    SidebarItem(
      icon: AppIcons.localPrintshopOutlined,
      label: 'Barcode Sticker',
      shortcut: '5',
      group: 'Printer',
    ),
    SidebarItem(
      icon: AppIcons.paymentsOutlined,
      label: 'Employee Salary',
      shortcut: 'M',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Pay Salary',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Sale Summary',
      shortcut: 'S',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.listAlt,
      label: 'Salesman Sale Report',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.shoppingCartCheckoutOutlined,
      label: 'Purchase Summary',
      shortcut: 'Shift+S',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.trendingUpOutlined,
      label: 'Branch Target',
      shortcut: 'Shift+Q',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.paymentsOutlined,
      label: 'Employee Salary Report',
      shortcut: 'Shift+M',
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
      icon: AppIcons.trendingUpOutlined,
      label: 'Profit & Loss',
      group: 'Reports',
    ),
    SidebarItem(
      icon: AppIcons.accountBalanceWalletOutlined,
      label: 'Zakat Report',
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
      icon: AppIcons.inventory2Outlined,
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
      icon: AppIcons.accessTimeOutlined,
      label: 'Staff Attendance',
      shortcut: 'N',
      group: 'Attendance',
    ),
  ];

  static const _shortcutsItem = SidebarItem(
    icon: AppIcons.infoOutline,
    label: 'Keyboard Shortcuts',
    shortcut: 'Shift+H',
  );

  static const _pages = [
    OverviewScreen(),
    HeadOfficeScreen(),
    BranchesScreen(),
    UsersScreen(),
    // Edit/delete allowed; delete is refused while stock still uses the row.
    ProductsScreen(),
    SizesScreen(showSizeGroups: true),
    ColorsScreen(),
    BrandsScreen(),
    CategorysScreen(),
    TypesScreen(),
    // Head office ka stock — add ho sakta hai, edit/delete nahi.
    HeadOfficeStockScreen(),
    // Har branch ka stock — sirf dekhne ke liye.
    BranchStockScreen(allBranches: true),
    PurchaseInvoiceScreen(),
    PurchaseReturnScreen(),
    // Companies head-office se juri hain (system mein ek hi head office).
    CompaniesScreen(),
    CompanyPaymentScreen(),
    HeadOfficeCashCounterScreen(),
    // Head office ka apna expense.
    HeadOfficeExpenseScreen(),
    // Admin kisi bhi branch ka expense add/edit kar sakta hai.
    BranchExpenseScreen(),
    // Branches ne Head Office ko jo amount pay ki — accept/reject + report.
    BranchPaymentsScreen(),
    // Head office se branch ko stock assign — assigned_by = head office id.
    HoAssignStockScreen(),
    // Assignment history — head office ne jo stock branches ko diya.
    HoAssignStockListScreen(),
    // Branch → branch transfers ki history (sab branches).
    HoAssignStockListScreen(byBranch: true),
    // Branches se Admin (Head Office) ko jo stock returns aate hain — accept/reject.
    IncomingBranchReturnsScreen(),
    // Branches ke sale claims (kharab product) — approve par branch stock se minus.
    IncomingSaleClaimsScreen(),
    BranchInvoiceDiscountScreen(),
    SaleDiscountTiersScreen(),
    B1g1OffersScreen(),
    BranchTargetScreen(),
    PairIncentiveReportScreen(),
    BankHeadsScreen(),
    BankEntriesScreen(),
    BankStatementScreen(),
    AssignPrinterScreen(),
    BarcodeStickerScreen(),
    EmployeeSalaryScreen(),
    PaySalaryScreen(),
    SaleSummaryReportScreen(),
    SaleSummaryReportScreen(salesmanMode: true),
    PurchaseSummaryReportScreen(),
    BranchTargetReportScreen(),
    EmployeeSalaryReportScreen(),
    CashCounterReportScreen(),
    DiscountReportScreen(),
    B1g1ReportScreen(),
    ExpenseReportScreen(),
    CustomerReportScreen(),
    SaleClaimReportScreen(),
    StockAssignReportScreen(),
    StockReturnReportScreen(),
    StockReportScreen(),
    BranchPaymentReportScreen(),
    ProfitLossReportScreen(),
    ZakatReportScreen(),
    BranchGraphReportScreen(report: BranchGraphReport.dailySale),
    BranchGraphReportScreen(report: BranchGraphReport.hourlySale),
    BranchGraphReportScreen(report: BranchGraphReport.topArticles),
    BranchGraphReportScreen(report: BranchGraphReport.category),
    BranchGraphReportScreen(report: BranchGraphReport.brand),
    BranchGraphReportScreen(report: BranchGraphReport.size),
    BranchGraphReportScreen(report: BranchGraphReport.stockAlert),
    BranchGraphReportScreen(report: BranchGraphReport.staff),
    BranchGraphReportScreen(report: BranchGraphReport.customers),
    StaffAttendanceScreen(allBranches: true),
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final pendingClaims =
        ref
            .watch(incomingSaleClaimsProvider)
            .value
            ?.where((c) => c.isPending)
            .length ??
        0;
    // Branch ne stock return kiya — notification + sidebar badge.
    // Branch ne naya sale claim bheja — notification (sidebar badge pehle se hai).
    final claimsIndex = _navItems.indexWhere(
      (i) => i.label == 'Branch Sale Claims',
    );
    ref.listen(incomingSaleClaimNotifyProvider, (_, next) {
      final number = next.value;
      if (number == null) return;
      showStockNotification(
        context,
        title: 'New sale claim from a branch',
        subtitle: number.isEmpty
            ? 'Approve or reject'
            : 'Claim $number — approve or reject',
        icon: Icons.warning_amber_rounded,
        onView: claimsIndex < 0
            ? null
            : () => setState(() => _index = claimsIndex),
      );
    });
    final returnsIndex = _navItems.indexWhere(
      (i) => i.label == 'Incoming Branch Returns',
    );
    ref.listen(incomingBranchReturnNotifyProvider, (_, next) {
      final number = next.value;
      if (number == null) return;
      showStockNotification(
        context,
        title: 'Stock returned by a branch',
        subtitle: number.isEmpty
            ? 'Accept or reject'
            : 'Return $number — accept or reject',
        icon: Icons.assignment_return_outlined,
        onView: returnsIndex < 0
            ? null
            : () => setState(() => _index = returnsIndex),
      );
    });
    final pendingReturns =
        ref
            .watch(incomingBranchReturnsProvider)
            .value
            ?.where((r) => r.status == 'pending')
            .length ??
        0;
    final withBadge = [
      for (final item in _navItems)
        item.label == 'Branch Sale Claims'
            ? item.withBadge(pendingClaims)
            : item.label == 'Incoming Branch Returns'
            ? item.withBadge(pendingReturns)
            : item,
    ];
    // "Reports" group Keyboard Shortcuts ke neeche, sidebar ke aakhir mein.
    final mainIdx = [
      for (var i = 0; i < _navItems.length; i++)
        if (_navItems[i].group != 'Reports') i,
    ];
    final reportIdx = [
      for (var i = 0; i < _navItems.length; i++)
        if (_navItems[i].group == 'Reports') i,
    ];
    final order = [...mainIdx, ...reportIdx];
    return SidebarShell(
      navItems: [
        for (final i in mainIdx) withBadge[i],
        _shortcutsItem,
        for (final i in reportIdx) withBadge[i],
      ],
      pages: [
        for (final i in mainIdx) _pages[i],
        ShortcutsScreen(items: [for (final i in order) withBadge[i]]),
        for (final i in reportIdx) _pages[i],
      ],
      selectedIndex: _index,
      userName: user?.username ?? '',
      userRole: user?.roleDisplayName ?? '',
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
