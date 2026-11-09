/// Admin dashboard graphs ka data — RPC `admin_dashboard_charts` ka jawab.
class DailyPoint {
  final DateTime day;
  final double netSale,
      profit,
      pairs,
      b1g1Pairs,
      discount,
      invoices,
      returnAmount,
      returns,
      exchanges,
      claims,
      cashIn,
      cashOut;

  const DailyPoint({
    required this.day,
    this.netSale = 0,
    this.profit = 0,
    this.pairs = 0,
    this.b1g1Pairs = 0,
    this.discount = 0,
    this.invoices = 0,
    this.returnAmount = 0,
    this.returns = 0,
    this.exchanges = 0,
    this.claims = 0,
    this.cashIn = 0,
    this.cashOut = 0,
  });

  factory DailyPoint.fromJson(Map<String, dynamic> j) => DailyPoint(
    day: DateTime.parse('${j['day']}'),
    netSale: _d(j['net_sale']),
    profit: _d(j['profit']),
    pairs: _d(j['pairs']),
    b1g1Pairs: _d(j['b1g1_pairs']),
    discount: _d(j['discount']),
    invoices: _d(j['invoices']),
    returnAmount: _d(j['return_amount']),
    returns: _d(j['returns']),
    exchanges: _d(j['exchanges']),
    claims: _d(j['claims']),
    cashIn: _d(j['cash_in']),
    cashOut: _d(j['cash_out']),
  );
}

/// Top-N lists (articles, category, staff, customers, stock…) ki ek row.
class ChartRow {
  final String name;
  final double amount, profit, quantity, invoices, stock;
  const ChartRow({
    required this.name,
    this.amount = 0,
    this.profit = 0,
    this.quantity = 0,
    this.invoices = 0,
    this.stock = 0,
  });

  factory ChartRow.fromJson(Map<String, dynamic> j) => ChartRow(
    name: '${j['name'] ?? '—'}',
    // sold (high-sale-low-stock) aur value (dead stock) alag keys se aate hain.
    amount: _d(j['amount'] ?? j['value']),
    profit: _d(j['profit']),
    quantity: _d(j['quantity'] ?? j['sold']),
    invoices: _d(j['invoices']),
    stock: _d(j['stock']),
  );
}

class BranchSaleRow {
  final String id, name;
  final double netSale, invoices, pairs;
  const BranchSaleRow({
    required this.id,
    required this.name,
    required this.netSale,
    required this.invoices,
    required this.pairs,
  });

  factory BranchSaleRow.fromJson(Map<String, dynamic> j) => BranchSaleRow(
    id: '${j['branch_id']}',
    name: '${j['name'] ?? 'Branch'}',
    netSale: _d(j['net_sale']),
    invoices: _d(j['invoices']),
    pairs: _d(j['pairs']),
  );
}

class AdminCharts {
  final List<DailyPoint> daily;
  final List<double> hourly; // 24 values
  final List<BranchSaleRow> branches;
  final List<ChartRow> topSelling,
      topProfit,
      byCategory,
      byBrand,
      bySize,
      highSaleLowStock,
      deadStock,
      staff,
      customers;

  const AdminCharts({
    this.daily = const [],
    this.hourly = const [],
    this.branches = const [],
    this.topSelling = const [],
    this.topProfit = const [],
    this.byCategory = const [],
    this.byBrand = const [],
    this.bySize = const [],
    this.highSaleLowStock = const [],
    this.deadStock = const [],
    this.staff = const [],
    this.customers = const [],
  });

  double sum(double Function(DailyPoint) f) =>
      daily.fold<double>(0, (s, p) => s + f(p));

  factory AdminCharts.fromJson(Map<String, dynamic> j) {
    List<ChartRow> rows(String k) => [
      for (final e in (j[k] as List? ?? const []))
        ChartRow.fromJson(e as Map<String, dynamic>),
    ];
    return AdminCharts(
      daily: [
        for (final e in (j['daily'] as List? ?? const []))
          DailyPoint.fromJson(e as Map<String, dynamic>),
      ],
      hourly: [
        for (final e in (j['hourly'] as List? ?? const []))
          _d((e as Map)['amount']),
      ],
      branches: [
        for (final e in (j['branch_wise'] as List? ?? const []))
          BranchSaleRow.fromJson(e as Map<String, dynamic>),
      ],
      topSelling: rows('top_selling'),
      topProfit: rows('top_profit'),
      byCategory: rows('by_category'),
      byBrand: rows('by_brand'),
      bySize: rows('by_size'),
      highSaleLowStock: rows('high_sale_low_stock'),
      deadStock: rows('dead_stock'),
      staff: rows('staff_wise'),
      customers: rows('top_customers'),
    );
  }
}

double _d(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? 0;
}
