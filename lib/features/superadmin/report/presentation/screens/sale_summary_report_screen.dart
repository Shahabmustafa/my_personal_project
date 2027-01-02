import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/pagination/load_more_list_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateNotifierProvider;
import '../../data/model/sale_transaction_row.dart';
import '../providers/sale_report_providers.dart' show saleReportRepositoryProvider;
import '../providers/sale_summary_provider.dart';
import '../widgets/report_branch_filter_dropdown.dart';
import '../widgets/report_date_filter_dialog.dart';
import '../widgets/report_detail_panel.dart';
import '../widgets/report_page.dart';
import '../widgets/report_summary_card.dart';
import '../widgets/report_table_shell.dart';
import '../../../../branch/shared/current_branch_provider.dart';
import '../../../../branch/branch_counters/presentation/branch_counter_providers.dart'
    show myCounterIdProvider, branchCountersProvider;

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/utils/responsive.dart';
import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/error_view.dart';
import 'package:safishoe_app/core/service/print/print_service.dart';
import 'package:safishoe_app/core/widget/branch_filter_dropdown.dart';

/// Sale Invoice, Sale Return aur Sale Exchange teeno — ek hi combined list
/// mein (newest first), top par Total Sale / Total Return / Exchange /
/// Net Total Sale cards ke sath.
class SaleSummaryReportScreen extends ConsumerStatefulWidget {
  /// Branch-role users ke liye: true hone par sirf apni branch ka data
  /// dikhta hai — branch filter dropdown aur "Branch" column hide ho jate
  /// hain, aur data hamesha [currentBranchIdProvider] tak restricted rehta hai.
  final bool restrictToOwnBranch;

  /// true ho to "Salesman Sale Report": alag state, salesman dropdown aur
  /// title (invoices ki wahi list + detail panel).
  final bool salesmanMode;

  const SaleSummaryReportScreen({
    super.key,
    this.restrictToOwnBranch = false,
    this.salesmanMode = false,
  });

  @override
  ConsumerState<SaleSummaryReportScreen> createState() => _SaleSummaryReportScreenState();
}

class _SaleSummaryReportScreenState extends ConsumerState<SaleSummaryReportScreen> {
  static const _saleColor = Color(0xFF22A06B);
  static const _returnColor = Colors.red;
  static const _exchangeColor = Color(0xFF6C4DE0);
  static const _netColor = AppColors.lightPrimary;

  StateNotifierProvider<SaleSummaryNotifier, SaleSummaryState> get _provider =>
      widget.salesmanMode ? salesmanSaleProvider : saleSummaryProvider;
  String get _title =>
      widget.salesmanMode ? 'Salesman Sale Report' : 'Sale Summary';

  SaleTransactionRow? _selectedRow;
  Widget? _selectedBody;
  String? _loadingId;

  @override
  void initState() {
    super.initState();
    if (widget.restrictToOwnBranch) {
      // Build ke dauran provider modify nahi ho sakta — frame ke baad set karo.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyOwnScope();
      });
    }
  }

  /// Apni branch + (manager ho to) apna counter — doosre counter ka data nahi.
  void _applyOwnScope() {
    ref.read(_provider.notifier).setBranch(
          ref.read(currentBranchIdProvider),
          counterId: ref.read(myCounterIdProvider),
        );
  }

  Color _rowColor(SaleTransactionType type) => switch (type) {
        SaleTransactionType.sale => _saleColor,
        SaleTransactionType.saleReturn => _returnColor,
        SaleTransactionType.exchange => _exchangeColor,
      };

  /// Row ka invoice / return / exchange us branch ke assigned printer ke
  /// design mein thermal printer par print karta hai.
  Future<void> _print(SaleTransactionRow t) async {
    if (_loadingId == t.id) return; // pehla print abhi chal raha hai
    setState(() => _loadingId = t.id);
    final repo = ref.read(saleReportRepositoryProvider);
    try {
      switch (t.type) {
        case SaleTransactionType.sale:
          final inv = await repo.getInvoiceById(t.id);
          final printer = await repo.getBranchPrinter(inv.branchId);
          await ThermalPrintService.printSaleInvoice(inv, printer: printer);
        case SaleTransactionType.saleReturn:
          final ret = await repo.getReturnById(t.id);
          final printer = await repo.getBranchPrinter(ret.branchId);
          await ThermalPrintService.printSaleReturn(ret, printer: printer);
        case SaleTransactionType.exchange:
          final exc = await repo.getExchangeById(t.id);
          final printer = await repo.getBranchPrinter(exc.branchId);
          await ThermalPrintService.printSaleExchange(exc, printer: printer);
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.error(friendlyError(e, prefix: 'Print failed: '));
    } finally {
      if (mounted) setState(() => _loadingId = null);
    }
  }

  Future<void> _viewDetail(SaleTransactionRow t) async {
    setState(() => _loadingId = t.id);
    final repo = ref.read(saleReportRepositoryProvider);
    try {
      final Widget body = switch (t.type) {
        SaleTransactionType.sale =>
          InvoiceDetailBody(
              invoice: await repo.getInvoiceById(t.id),
              showPurchase: !widget.restrictToOwnBranch),
        SaleTransactionType.saleReturn =>
          ReturnDetailBody(
              saleReturn: await repo.getReturnById(t.id),
              showPurchase: !widget.restrictToOwnBranch),
        SaleTransactionType.exchange =>
          ExchangeDetailBody(
              exchange: await repo.getExchangeById(t.id),
              showPurchase: !widget.restrictToOwnBranch),
      };
      if (!mounted) return;
      setState(() => _loadingId = null);
      final subtitle = '${t.branchName ?? '—'} · ${_fmtDateTime(t.createdAt)}';
      if (Responsive(context).isMobile) {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => _MobileDetailScreen(
            title: t.number,
            subtitle: subtitle,
            accent: _rowColor(t.type),
            onPrint: () => _print(t),
            child: body,
          ),
        ));
      } else {
        setState(() {
          _selectedRow = t;
          _selectedBody = body;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingId = null);
      AppToast.error(friendlyError(e, prefix: 'Failed to load detail: '));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    final notifier = ref.read(_provider.notifier);
    // Counters der se load hon to manager ka counter baad mein bhi lag jaye.
    if (widget.restrictToOwnBranch) {
      ref.listen(myCounterIdProvider, (prev, next) {
        if (prev != next) _applyOwnScope();
      });
    }
    final totals = state.totals;
    final isMobile = Responsive(context).isMobile;
    // Mobile par filters do-do ek row mein (pehle har dropdown alag row le
    // leta tha aur screen filters se bhar jati thi).
    final halfW = (MediaQuery.of(context).size.width - 24 - 8) / 2;

    Future<void> openDateFilter() async {
      final result = await showDialog<(DateTime?, DateTime?)?>(
        context: context,
        builder: (_) => ReportDateFilterDialog(
            initialStart: state.startDate, initialEnd: state.endDate),
      );
      if (result != null) {
        notifier.applyDateRange(result.$1, result.$2);
      }
    }

    final typeDropdown = BranchFilterDropdown(
      label: 'Type',
      width: isMobile ? halfW : 170,
      allLabel: 'All',
      options: const {'sale': 'Sale', 'return': 'Return', 'exchange': 'Exchange'},
      value: state.typeFilter,
      onChanged: notifier.setType,
    );

    final payDropdown = BranchFilterDropdown(
      label: 'Payment',
      width: isMobile ? halfW : 170,
      allLabel: 'All',
      options: const {'cash': 'Cash', 'card': 'Card', 'cash_card': 'Cash + Card'},
      value: state.payFilter,
      onChanged: notifier.setPayment,
    );

    final branchForOptions = widget.restrictToOwnBranch
        ? ref.read(currentBranchIdProvider)
        : state.branchId;
    final salesmanDropdown = !widget.salesmanMode
        ? const SizedBox.shrink()
        : BranchFilterDropdown(
            label: 'Salesman',
            width: isMobile ? halfW : 220,
            allLabel: 'All Salesmen',
            options: ref
                    .watch(salesmanOptionsProvider(
                        branchForOptions == '' ? null : branchForOptions))
                    .asData
                    ?.value ??
                const {},
            value: state.salesmanId,
            onChanged: notifier.setSalesman,
          );

    // Branch chuni ho aur uske 1 se zyada counters hon to Counter dropdown.
    final counterBranchId = widget.restrictToOwnBranch ? null : state.branchId;
    final counters = counterBranchId == null
        ? const []
        : (ref.watch(branchCountersProvider(counterBranchId)).asData?.value ??
            const []);
    final showCounter = counters.length > 1;
    final counterDropdown = !showCounter
        ? const SizedBox.shrink()
        : BranchFilterDropdown(
            label: 'Counter',
            width: isMobile ? halfW : 220,
            allLabel: 'All Counters',
            options: {for (final c in counters) c.id as String: c.label as String},
            value: state.counterId,
            onChanged: notifier.setCounter,
          );

    final header = isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_title,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    icon: const AppIcon(AppIcons.refresh, size: 18),
                    onPressed: notifier.load,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!widget.restrictToOwnBranch)
                    ReportBranchFilterDropdown(
                        width: halfW,
                        value: state.branchId,
                        onChanged: notifier.setBranch),
                  if (showCounter) counterDropdown,
                  if (widget.salesmanMode) salesmanDropdown,
                  typeDropdown,
                  payDropdown,
                  OutlinedButton.icon(
                    icon: const AppIcon(AppIcons.filterAltOutlined, size: 18),
                    label: const Text('Filter'),
                    onPressed: openDateFilter,
                  ),
                ],
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: Text(_title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              ),
              if (!widget.restrictToOwnBranch) ...[
                ReportBranchFilterDropdown(value: state.branchId, onChanged: notifier.setBranch),
                const SizedBox(width: 8),
              ],
              if (showCounter) ...[
                counterDropdown,
                const SizedBox(width: 8),
              ],
              if (widget.salesmanMode) ...[
                salesmanDropdown,
                const SizedBox(width: 8),
              ],
              typeDropdown,
              const SizedBox(width: 8),
              payDropdown,
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const AppIcon(AppIcons.filterAltOutlined, size: 18),
                label: const Text('Filter'),
                onPressed: openDateFilter,
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const AppIcon(AppIcons.refresh, size: 18),
                onPressed: notifier.load,
              ),
            ],
          );

    final summaryCards = isMobile
        ? LayoutBuilder(
            builder: (context, c) {
              const gap = 12.0;
              final cardW = (c.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(
                    width: cardW,
                    child: ReportSummaryCard(
                      label: 'Total Sale',
                      value: 'Rs. ${totals.totalSale.toStringAsFixed(0)}',
                      icon: AppIcons.pointOfSaleOutlined,
                      color: _saleColor,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: ReportSummaryCard(
                      label: 'Total Return',
                      value: 'Rs. ${totals.totalReturn.toStringAsFixed(0)}',
                      icon: AppIcons.assignmentReturnOutlined,
                      color: _returnColor,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: ReportSummaryCard(
                      label: 'Exchange (Received)',
                      value: 'Rs. ${totals.exchangeReceived.toStringAsFixed(0)}',
                      icon: AppIcons.swapHorizOutlined,
                      color: _exchangeColor,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: ReportSummaryCard(
                      label: 'Exchange (Refunded)',
                      value: 'Rs. ${totals.exchangeRefunded.toStringAsFixed(0)}',
                      icon: AppIcons.swapHorizOutlined,
                      color: _exchangeColor,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: ReportSummaryCard(
                      label: 'Net Total Sale',
                      value: 'Rs. ${totals.netTotalSale.toStringAsFixed(0)}',
                      icon: AppIcons.accountBalanceWalletOutlined,
                      color: _netColor,
                    ),
                  ),
                ],
              );
            },
          )
        : Row(children: [
            Expanded(
              child: ReportSummaryCard(
                label: 'Total Sale',
                value: 'Rs. ${totals.totalSale.toStringAsFixed(0)}',
                icon: AppIcons.pointOfSaleOutlined,
                color: _saleColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ReportSummaryCard(
                label: 'Total Return',
                value: 'Rs. ${totals.totalReturn.toStringAsFixed(0)}',
                icon: AppIcons.assignmentReturnOutlined,
                color: _returnColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ReportSummaryCard(
                label: 'Exchange (Received)',
                value: 'Rs. ${totals.exchangeReceived.toStringAsFixed(0)}',
                icon: AppIcons.swapHorizOutlined,
                color: _exchangeColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ReportSummaryCard(
                label: 'Exchange (Refunded)',
                value: 'Rs. ${totals.exchangeRefunded.toStringAsFixed(0)}',
                icon: AppIcons.swapHorizOutlined,
                color: _exchangeColor,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ReportSummaryCard(
                label: 'Net Total Sale',
                value: 'Rs. ${totals.netTotalSale.toStringAsFixed(0)}',
                icon: AppIcons.accountBalanceWalletOutlined,
                color: _netColor,
              ),
            ),
          ]);

    final content = isMobile
        ? (state.isLoading
            ? const AppLoading()
            : state.transactions.isEmpty
                ? const Center(child: Text('No transactions found'))
                : _MobileTransactionList(
                    transactions: state.transactions,
                    restrictToOwnBranch: widget.restrictToOwnBranch,
                    loadingId: _loadingId,
                    rowColor: _rowColor,
                    fmtDateTime: _fmtDateTime,
                    onView: _viewDetail,
                    onLoadMore: notifier.loadMore,
                    isLoadingMore: state.isLoadingMore,
                  ))
        : Stack(
            children: [
              Positioned.fill(
                child: state.isLoading
                    ? const AppLoading()
                    : state.transactions.isEmpty
                        ? const Center(child: Text('No transactions found'))
                        : ReportTableShell(
                              onLoadMore: notifier.loadMore,
                              isLoadingMore: state.isLoadingMore,
                              columns: [
                                // View icon sab se pehle: chhoti screen par
                                // table horizontal scroll hoti hai aur aakhri
                                // column nazar hi nahi aata tha.
                                const DataColumn(label: Text('View')),
                                const DataColumn(label: Text('Type')),
                                const DataColumn(label: Text('Number')),
                                if (!widget.restrictToOwnBranch)
                                  const DataColumn(label: Text('Branch')),
                                const DataColumn(label: Text('Customer')),
                                const DataColumn(label: Text('Salesman')),
                                const DataColumn(label: Text('Manager')),
                                const DataColumn(label: Text('Counter')),
                                const DataColumn(label: Text('Date')),
                                const DataColumn(label: Text('Sub Total'), numeric: true),
                                const DataColumn(label: Text('Discount'), numeric: true),
                                const DataColumn(label: Text('Points Discount'), numeric: true),
                                const DataColumn(label: Text('Total'), numeric: true),
                              ],
                              rows: state.transactions
                                  .map((t) => DataRow(
                                        selected: _selectedRow?.id == t.id,
                                        // Poori row par click bhi invoice kholta hai.
                                        onSelectChanged: _loadingId == null
                                            ? (_) => _viewDetail(t)
                                            : null,
                                        cells: [
                                          DataCell(
                                            _loadingId == t.id
                                                ? const SizedBox(
                                                    width: 19,
                                                    height: 19,
                                                    child:
                                                        CircularProgressIndicator(strokeWidth: 2),
                                                  )
                                                : Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      IconButton(
                                                        icon: const AppIcon(
                                                            AppIcons.visibilityOutlined,
                                                            size: 19),
                                                        tooltip: 'View',
                                                        onPressed: () => _viewDetail(t),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                          DataCell(
                                              _TypeBadge(type: t.type, color: _rowColor(t.type))),
                                          DataCell(Text(t.number,
                                              style:
                                                  const TextStyle(fontWeight: FontWeight.w600))),
                                          if (!widget.restrictToOwnBranch)
                                            DataCell(Text(t.branchName ?? '—')),
                                          DataCell(Text(t.customerName ?? '—')),
                                          DataCell(Text(t.salesmanName ?? '—')),
                                          DataCell(Text(t.managerName ?? '—')),
                                          DataCell(Text(t.counterName ?? '—')),
                                          DataCell(Text(_fmtDateTime(t.createdAt))),
                                          DataCell(Text(_rs(t.subTotal))),
                                          DataCell(Text(_rs(t.discount.abs()),
                                              style: const TextStyle(color: Color(0xFFE56A00)))),
                                          DataCell(Text(_rs(t.pointsDiscount),
                                              style: const TextStyle(color: Color(0xFFE56A00)))),
                                          DataCell(Text(
                                            '${t.amount < 0 ? '- ' : ''}Rs. ${t.amount.abs().toStringAsFixed(0)}',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: _rowColor(t.type)),
                                          )),
                                        ],
                                      ))
                                  .toList(),
                            ),
              ),
              if (_selectedRow != null && _selectedBody != null)
                ReportDetailOverlay(
                  title: _selectedRow!.number,
                  subtitle:
                      '${_selectedRow!.branchName ?? '—'} · ${_fmtDateTime(_selectedRow!.createdAt)}',
                  accent: _rowColor(_selectedRow!.type),
                  onPrint: () => _print(_selectedRow!),
                  onClose: () => setState(() {
                    _selectedRow = null;
                    _selectedBody = null;
                  }),
                  child: _selectedBody!,
                ),
            ],
          );

    return ReportPage(
      top: [
        header,
        const SizedBox(height: 16),
        summaryCards,
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ErrorView(error: state.error, onRetry: notifier.load),
          ),
        const SizedBox(height: 16),
      ],
      content: content,
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _fmtDateTime(DateTime d) {
    final local = d.toLocal();
    final hour24 = local.hour;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final period = hour24 < 12 ? 'AM' : 'PM';
    final time =
        '${hour12.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} $period';
    return '${_fmtDate(local)} $time';
  }
}

String _rs(double v) =>
    '${v < 0 ? '- ' : ''}Rs. ${v.abs().toStringAsFixed(0)}';

class _TypeBadge extends StatelessWidget {
  final SaleTransactionType type;
  final Color color;
  const _TypeBadge({required this.type, required this.color});

  @override
  Widget build(BuildContext context) {
    final label = switch (type) {
      SaleTransactionType.sale => 'Sale',
      SaleTransactionType.saleReturn => 'Return',
      SaleTransactionType.exchange => 'Exchange',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// Mobile-width fallback for the transactions table — one compact card per
/// row instead of a horizontally-cramped DataTable. Tapping a card opens the
/// same detail as the desktop "View" action.
class _MobileTransactionList extends StatelessWidget {
  final List<SaleTransactionRow> transactions;
  final bool restrictToOwnBranch;
  final String? loadingId;
  final Color Function(SaleTransactionType) rowColor;
  final String Function(DateTime) fmtDateTime;
  final ValueChanged<SaleTransactionRow> onView;
  final VoidCallback? onLoadMore;
  final bool isLoadingMore;

  const _MobileTransactionList({
    this.onLoadMore,
    this.isLoadingMore = false,
    required this.transactions,
    required this.restrictToOwnBranch,
    required this.loadingId,
    required this.rowColor,
    required this.fmtDateTime,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    return LoadMoreListView(
      onLoadMore: onLoadMore,
      isLoadingMore: isLoadingMore,
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: transactions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final t = transactions[i];
        final color = rowColor(t.type);
        final isLoading = loadingId == t.id;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: isLoading ? null : () => onView(t),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7E9F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _TypeBadge(type: t.type, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(t.number,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (isLoading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const AppIcon(AppIcons.chevronRight, size: 18, color: Color(0xFF8A8FA3)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (!restrictToOwnBranch) t.branchName ?? '—',
                    t.customerName ?? '—',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Salesman: ${t.salesmanName ?? '—'} · Manager: ${t.managerName ?? '—'} · Counter: ${t.counterName ?? '—'}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  'Sub Total: ${_rs(t.subTotal)} · Discount: ${_rs(t.discount.abs())} · Points: ${_rs(t.pointsDiscount)}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(fmtDateTime(t.createdAt),
                        style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
                    Text(
                      '${t.amount < 0 ? '- ' : ''}Rs. ${t.amount.abs().toStringAsFixed(0)}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 13),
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
}

/// Full-screen route used for the transaction detail on mobile, replacing
/// the desktop's fixed-width [ReportDetailOverlay] side panel.
class _MobileDetailScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onPrint;
  final Widget child;

  const _MobileDetailScreen({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onPrint,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FC),
        foregroundColor: const Color(0xFF2D2D3A),
        elevation: 0,
        titleSpacing: 0,
        actions: [
          IconButton(
            icon: const AppIcon(AppIcons.printOutlined, size: 20),
            tooltip: 'Print',
            onPressed: onPrint,
          ),
        ],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent)),
            Text(subtitle,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8A8FA3)),
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}
