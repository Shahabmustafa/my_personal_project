import 'dart:async';

import 'package:flutter/material.dart';

/// `ListView.separated` jo scroll neeche pahunchne par aur rows laata hai.
///
/// * [onLoadMore] diya ho to server-side: neeche pahunchne par wo call hota hai
///   aur [isLoadingMore] true ho to spinner dikhta hai.
/// * [onLoadMore] null ho to client-side: [itemCount] poori list hai, widget
///   [pageSize] rows dikhata hai aur scroll par spinner ke saath agli rows judti hain.
class LoadMoreListView extends StatefulWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final IndexedWidgetBuilder? separatorBuilder;
  final VoidCallback? onLoadMore;
  final bool isLoadingMore;
  final EdgeInsetsGeometry? padding;
  final int pageSize;
  final ScrollController? controller;
  final ScrollPhysics? physics;

  const LoadMoreListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.separatorBuilder,
    this.onLoadMore,
    this.isLoadingMore = false,
    this.padding,
    this.pageSize = 30,
    this.controller,
    this.physics,
  });

  @override
  State<LoadMoreListView> createState() => _LoadMoreListViewState();
}

class _LoadMoreListViewState extends State<LoadMoreListView> {
  ScrollController? _own;
  ScrollController get _ctrl => widget.controller ?? (_own ??= ScrollController());

  int _limit = 0;
  bool _clientLoading = false;
  Timer? _timer;

  bool get _client => widget.onLoadMore == null;
  int get _shown => _client
      ? (widget.itemCount < _eff ? widget.itemCount : _eff)
      : widget.itemCount;
  int get _eff => _limit == 0 ? widget.pageSize : _limit;
  bool get _loading => _client ? _clientLoading : widget.isLoadingMore;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant LoadMoreListView old) {
    super.didUpdateWidget(old);
    if (widget.itemCount < old.itemCount) _limit = 0; // filter narrowed
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.removeListener(_onScroll);
    _own?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_ctrl.hasClients) return;
    final p = _ctrl.position;
    if (p.pixels < p.maxScrollExtent - 300) return;
    if (!_client) {
      widget.onLoadMore!();
      return;
    }
    if (_clientLoading || _shown >= widget.itemCount) return;
    setState(() => _clientLoading = true);
    _timer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _limit = _eff + widget.pageSize;
        _clientLoading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final extra = _loading ? 1 : 0;
    return ListView.separated(
      controller: _ctrl,
      physics: widget.physics,
      padding: widget.padding,
      itemCount: shown + extra,
      separatorBuilder: (c, i) => i >= shown - 1
          ? const SizedBox.shrink()
          : (widget.separatorBuilder?.call(c, i) ?? const SizedBox.shrink()),
      itemBuilder: (c, i) => i >= shown
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : widget.itemBuilder(c, i),
    );
  }
}
