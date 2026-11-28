import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Dashboard ke chote reusable charts: gradient bars, area line, do-rang bars
/// aur horizontal "top-N" bars. Sab fl_chart par bane hain.
const _axis = Color(0xFFD1D5DB);
const _axisLabel = Color(0xFF9CA3AF);
const _grid = Color(0xFFEEEEEE);

/// 1,64,383 ki jagah chota form: 1.6L, 28k, 2.4M (PKR dashboards ke liye).
String shortNum(double v) {
  final a = v.abs();
  final sign = v < 0 ? '-' : '';
  if (a >= 10000000) return '$sign${(a / 10000000).toStringAsFixed(1)}Cr';
  if (a >= 100000) return '$sign${(a / 100000).toStringAsFixed(1)}L';
  if (a >= 1000) return '$sign${(a / 1000).toStringAsFixed(a >= 10000 ? 0 : 1)}k';
  return '$sign${a.toStringAsFixed(a == a.roundToDouble() ? 0 : 1)}';
}

/// Poori rakam: 164383 -> "164,383".
String fullNum(double v) {
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}$b';
}

/// Card jis mein har graph baithta hai.
class DashCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  const DashCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1D23),
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8A8FA3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final double height;
  const _Empty({this.height = 120});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: const Center(
      child: Text('No data', style: TextStyle(color: _axisLabel)),
    ),
  );
}

FlTitlesData _titles({
  required List<String> labels,
  required double leftInterval,
  required String Function(double) leftFmt,
  int labelEvery = 1,
}) => FlTitlesData(
  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
  leftTitles: AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 42,
      interval: leftInterval,
      getTitlesWidget: (v, m) => Text(
        leftFmt(v),
        style: const TextStyle(fontSize: 9, color: _axisLabel),
      ),
    ),
  ),
  bottomTitles: AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 24,
      interval: 1,
      getTitlesWidget: (v, m) {
        final i = v.round();
        if (v != i.toDouble() ||
            i < 0 ||
            i >= labels.length ||
            i % labelEvery != 0) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            labels[i],
            style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
          ),
        );
      },
    ),
  ),
);

({double minY, double maxY, double interval}) _scale(Iterable<double> vals) {
  var mx = 0.0, mn = 0.0;
  for (final v in vals) {
    if (v > mx) mx = v;
    if (v < mn) mn = v;
  }
  if (mx == 0 && mn == 0) mx = 1;
  mx *= 1.15;
  if (mn < 0) mn *= 1.15;
  return (minY: mn, maxY: mx, interval: (mx - mn) / 4);
}

FlGridData _gridData(double interval) => FlGridData(
  show: true,
  drawVerticalLine: false,
  horizontalInterval: interval <= 0 ? 1 : interval,
  getDrawingHorizontalLine: (_) => const FlLine(color: _grid, strokeWidth: 0.8),
);

/// Ek rang ke gradient bars (Sales, Pairs, Hourly, Discount…).
class DashBarChart extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final Color top;
  final Color bottom;
  final String Function(double) fmt;
  final double height;
  final int labelEvery;

  const DashBarChart({
    super.key,
    required this.labels,
    required this.values,
    required this.top,
    required this.bottom,
    this.fmt = shortNum,
    this.height = 210,
    this.labelEvery = 1,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty || values.every((v) => v == 0)) {
      return _Empty(height: height);
    }
    final sc = _scale(values);
    final few = values.length <= 8;
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          minY: sc.minY,
          maxY: sc.maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: _gridData(sc.interval),
          borderData: FlBorderData(
            show: true,
            border: const Border(
              left: BorderSide(color: _axis),
              bottom: BorderSide(color: _axis),
            ),
          ),
          titlesData: _titles(
            labels: labels,
            leftInterval: sc.interval,
            leftFmt: fmt,
            labelEvery: labelEvery,
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => few ? Colors.transparent : const Color(0xFF1F2333),
              tooltipPadding: few ? EdgeInsets.zero : const EdgeInsets.all(6),
              tooltipMargin: few ? 2 : 8,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                few ? fmt(rod.toY) : '${labels[g.x]}\n${fmt(rod.toY)}',
                TextStyle(
                  color: few ? const Color(0xFF374151) : Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: few ? 10.5 : 11,
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                showingTooltipIndicators: few && values[i] != 0 ? [0] : [],
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    width: values.length > 120
                        ? 1.5
                        : values.length > 45
                        ? 3
                        : values.length > 12
                        ? 8
                        : 26,
                    borderRadius: BorderRadius.circular(4),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: values[i] < 0
                          ? const [Color(0xFFE57373), Color(0xFFC62828)]
                          : [top, bottom],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Curved area line (Profit, Profit Margin %…).
class DashLineChart extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final Color color;
  final String Function(double) fmt;
  final double height;
  final int labelEvery;

  const DashLineChart({
    super.key,
    required this.labels,
    required this.values,
    required this.color,
    this.fmt = shortNum,
    this.height = 210,
    this.labelEvery = 1,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty || values.every((v) => v == 0)) {
      return _Empty(height: height);
    }
    final sc = _scale(values);
    final few = values.length <= 8;
    final spots = [
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];
    final bar = LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.25,
      preventCurveOverShooting: true,
      color: color,
      barWidth: 2.5,
      dotData: FlDotData(
        show: true,
        getDotPainter: (s, p, b, i) => FlDotCirclePainter(
          radius: 3.5,
          color: s.y < 0 ? const Color(0xFFE53935) : color,
          strokeWidth: 1.5,
          strokeColor: Colors.white,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: color.withValues(alpha: 0.12),
      ),
    );
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: sc.minY,
          maxY: sc.maxY,
          minX: -0.3,
          maxX: values.length - 1 + 0.3,
          gridData: _gridData(sc.interval),
          borderData: FlBorderData(
            show: true,
            border: const Border(
              left: BorderSide(color: _axis),
              bottom: BorderSide(color: _axis),
            ),
          ),
          titlesData: _titles(
            labels: labels,
            leftInterval: sc.interval,
            leftFmt: fmt,
            labelEvery: labelEvery,
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) =>
                  few ? Colors.transparent : const Color(0xFF1F2333),
              tooltipPadding: few ? EdgeInsets.zero : const EdgeInsets.all(6),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    few ? fmt(s.y) : '${labels[s.x.round()]}\n${fmt(s.y)}',
                    TextStyle(
                      color: few ? const Color(0xFF374151) : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: few ? 10.5 : 11,
                    ),
                  ),
              ],
            ),
          ),
          showingTooltipIndicators: few
              ? [
                  for (var i = 0; i < spots.length; i++)
                    ShowingTooltipIndicators([
                      LineBarSpot(bar, 0, spots[i]),
                    ]),
                ]
              : const [],
          lineBarsData: [bar],
        ),
      ),
    );
  }
}

/// Do series ek saath (Cash In vs Out, Exchanges vs Claims…).
class DashDualBarChart extends StatelessWidget {
  final List<String> labels;
  final List<double> a;
  final List<double> b;
  final Color colorA;
  final Color colorB;
  final String labelA;
  final String labelB;
  final String Function(double) fmt;
  final double height;
  final int labelEvery;

  const DashDualBarChart({
    super.key,
    required this.labels,
    required this.a,
    required this.b,
    required this.colorA,
    required this.colorB,
    required this.labelA,
    required this.labelB,
    this.fmt = shortNum,
    this.height = 210,
    this.labelEvery = 1,
  });

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty ||
        (a.every((v) => v == 0) && b.every((v) => v == 0))) {
      return _Empty(height: height);
    }
    final sc = _scale([...a, ...b]);
    final w = labels.length > 120
        ? 0.8
        : labels.length > 45
        ? 1.5
        : labels.length > 12
        ? 5.0
        : 13.0;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _Legend(colorA, labelA),
            const SizedBox(width: 12),
            _Legend(colorB, labelB),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: sc.maxY,
              alignment: BarChartAlignment.spaceAround,
              gridData: _gridData(sc.maxY / 4),
              borderData: FlBorderData(
                show: true,
                border: const Border(
                  left: BorderSide(color: _axis),
                  bottom: BorderSide(color: _axis),
                ),
              ),
              titlesData: _titles(
                labels: labels,
                leftInterval: sc.maxY / 4,
                leftFmt: fmt,
                labelEvery: labelEvery,
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => const Color(0xFF1F2333),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                    '${labels[g.x]}\n${ri == 0 ? labelA : labelB}: ${fmt(rod.toY)}',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < labels.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 2,
                    barRods: [
                      BarChartRodData(
                        toY: a[i],
                        width: w,
                        color: colorA,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      BarChartRodData(
                        toY: b[i],
                        width: w,
                        color: colorB,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
    ],
  );
}

/// Horizontal "top-N" bar list: naam | bar | (value + chhoti line).
class DashHBarRow {
  final String label;
  final double value; // bar ki lambai
  final String right;
  final String? sub;
  final Color? color;
  final VoidCallback? onTap;
  const DashHBarRow({
    required this.label,
    required this.value,
    required this.right,
    this.sub,
    this.color,
    this.onTap,
  });
}

class DashHBars extends StatelessWidget {
  final List<DashHBarRow> rows;
  final Color color;

  const DashHBars({super.key, required this.rows, required this.color});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const _Empty();
    final mx = rows.fold<double>(0, (a, r) => r.value.abs() > a ? r.value.abs() : a);
    return LayoutBuilder(builder: (context, box) {
    final narrow = box.maxWidth < 330;
    final labelW = narrow ? 72.0 : 120.0;
    final valueW = narrow ? 76.0 : 96.0;
    return Column(
      children: [
        for (final r in rows)
          InkWell(
            onTap: r.onTap,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  SizedBox(
                    width: labelW,
                    child: Text(
                      r.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, c) {
                        final frac = mx == 0 ? 0.0 : r.value.abs() / mx;
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            height: 14,
                            width: (c.maxWidth * frac).clamp(4.0, c.maxWidth),
                            decoration: BoxDecoration(
                              color: r.color ?? color,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: valueW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            r.right,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A1D23),
                            ),
                          ),
                        ),
                        if (r.sub != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              r.sub!,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF8A8FA3),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    });
  }
}
