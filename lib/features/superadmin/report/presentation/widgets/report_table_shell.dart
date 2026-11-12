import 'dart:async';

import 'package:flutter/material.dart';

/// Sale / Return / Exchange report screens ki table ka common shell —
/// full width le, andar se vertical + (zaroorat par) horizontal scroll,
/// aur rows ki spacing thori khuli rakhi hai.
///
/// Height bounded ho (e.g. `Expanded` ke andar) to header sticky rehta hai —
/// rows neeche scroll hoti hain, header upar tikka rehta hai.
class ReportTableShell extends StatefulWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;

  /// Server-side infinite scroll: scroll neeche pahunchne par call hota hai.
  /// Null ho to shell khud client-side paging karta hai (30 rows, phir spinner
  /// ke saath agli 30) — iske liye shell ko bounded height milni chahiye.
  final VoidCallback? onLoadMore;

  /// True ho to table ke neeche loading spinner dikhta hai.
  final bool isLoadingMore;

  const ReportTableShell({
    super.key,
    required this.columns,
    required this.rows,
    this.onLoadMore,
    this.isLoadingMore = false,
  });

  @override
  State<ReportTableShell> createState() => _ReportTableShellState();
}

class _ReportTableShellState extends State<ReportTableShell> {
  final _vScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _vScroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _vScroll.dispose();
    super.dispose();
  }

  static const _clientPage = 30;
  int _limit = _clientPage;
  bool _clientLoading = false;
  Timer? _timer;

  @override
  void didUpdateWidget(covariant ReportTableShell old) {
    super.didUpdateWidget(old);
    if (widget.rows.length < old.rows.length) _limit = _clientPage;
  }

  bool get _loading =>
      widget.onLoadMore != null ? widget.isLoadingMore : _clientLoading;

  List<DataRow> get _shownRows =>
      widget.onLoadMore != null || widget.rows.length <= _limit
          ? widget.rows
          : widget.rows.sublist(0, _limit);

  void _onScroll() {
    if (!_vScroll.hasClients) return;
    final pos = _vScroll.position;
    if (pos.pixels < pos.maxScrollExtent - 300) return;
    if (widget.onLoadMore != null) {
      widget.onLoadMore!();
      return;
    }
    if (_clientLoading || _limit >= widget.rows.length) return;
    setState(() => _clientLoading = true);
    _timer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _limit += _clientPage;
        _clientLoading = false;
      });
    });
  }

  Widget _body(double width) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // IntrinsicWidth + minWidth: table kam-az-kam poori screen width le,
          // taake rows header ke barabar phailen (sirf left mein na simatein).
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width),
              child: _table(),
            ),
          ),
          if (_loading)
            SizedBox(
              width: width,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
        ],
      );

  static const _headingHeight = 48.0;

  DataTable _table() => DataTable(
        // Row click sirf detail kholta hai — select checkbox nahi.
        showCheckboxColumn: false,
        headingRowColor: WidgetStateProperty.all(const Color(0xFFF7F8FC)),
        headingRowHeight: _headingHeight,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 60,
        columnSpacing: 34,
        horizontalMargin: 20,
        columns: widget.columns,
        rows: _shownRows,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: c.hasBoundedHeight
                ? SizedBox(
                    height: c.maxHeight,
                    child: Stack(
                      // minWidth (full width) table tak pahunche.
                      fit: StackFit.passthrough,
                      children: [
                        SingleChildScrollView(
                            controller: _vScroll, child: _body(c.maxWidth)),
                        // Sticky header: poori table ki copy, sirf heading
                        // row tak clip — is tarah column widths bilkul
                        // neeche wali table jaisi rehti hain.
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: _headingHeight + 1,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topLeft,
                              minHeight: 0,
                              maxHeight: double.infinity,
                              child: _table(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(child: _body(c.maxWidth)),
          ),
        ),
      ),
    );
  }
}
