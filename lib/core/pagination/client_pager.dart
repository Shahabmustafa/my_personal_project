import 'dart:async';

/// Client-side infinite scroll: poori list pehle se memory mein ho to bhi
/// screen sirf [pageSize] rows dikhati hai; scroll neeche pahunchne par
/// chhota loading spinner aata hai aur agli [pageSize] rows judti hain.
///
/// Screen ke `State` mein rakho, `onChange` mein `setState` do:
/// ```dart
/// late final _pager = ClientPager(onChange: () => setState(() {}));
/// final shown = _pager.take(rows);          // build mein
/// ReportTableShell(onLoadMore: () => _pager.loadMore(rows.length),
///                  isLoadingMore: _pager.isLoading, ...)
/// ```
/// Filter/search badalne par `_pager.reset()` call karo.
class ClientPager {
  ClientPager({required this.onChange, this.pageSize = 30});

  final void Function() onChange;
  final int pageSize;

  int _limit = 0;
  bool isLoading = false;
  Timer? _timer;

  int get limit => _limit == 0 ? pageSize : _limit;

  List<T> take<T>(List<T> all) => all.length <= limit ? all : all.sublist(0, limit);

  bool hasMore(int total) => limit < total;

  void loadMore(int total) {
    if (isLoading || !hasMore(total)) return;
    isLoading = true;
    onChange();
    _timer = Timer(const Duration(milliseconds: 350), () {
      _limit = limit + pageSize;
      isLoading = false;
      onChange();
    });
  }

  void reset() {
    _timer?.cancel();
    _limit = 0;
    isLoading = false;
  }

  void dispose() => _timer?.cancel();
}
