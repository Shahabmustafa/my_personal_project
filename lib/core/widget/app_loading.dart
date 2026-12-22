import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Data load hote waqt har jagah yehi dikhta hai (CircularProgressIndicator
/// ki jagah). Shimmer ki rows available height ke hisaab se fit hoti hain;
/// agar height unbounded ho (dialog / scroll view) to [fallbackRows] rows.
class AppLoading extends StatelessWidget {
  final int fallbackRows;
  final EdgeInsetsGeometry padding;

  const AppLoading({
    super.key,
    this.fallbackRows = 6,
    this.padding = const EdgeInsets.all(16),
  });

  static const double _rowHeight = 52;
  static const double _rowGap = 12;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFE6E8EC);
    final highlight =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF6F7F9);

    return LayoutBuilder(
      builder: (context, c) {
        final vPad = padding.vertical;
        int rows = fallbackRows;
        if (c.hasBoundedHeight) {
          final avail = c.maxHeight - vPad;
          rows = ((avail + _rowGap) / (_rowHeight + _rowGap)).floor();
          if (rows < 1) rows = 1;
          if (rows > 14) rows = 14;
        }
        final compact = c.hasBoundedHeight && c.maxHeight < 40;

        final content = Padding(
          padding: compact ? const EdgeInsets.all(6) : padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < (compact ? 1 : rows); i++) ...[
                if (i > 0) const SizedBox(height: _rowGap),
                _Row(compact: compact),
              ],
            ],
          ),
        );

        return ClipRect(
          child: Shimmer.fromColors(
            baseColor: base,
            highlightColor: highlight,
            child: content,
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  final bool compact;
  const _Row({required this.compact});

  @override
  Widget build(BuildContext context) {
    Widget bar(double h, {double? w}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
          ),
        );

    if (compact) return bar(14);

    return SizedBox(
      height: AppLoading._rowHeight,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(12),
                const SizedBox(height: 8),
                FractionallySizedBox(widthFactor: 0.6, child: bar(10)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          bar(14, w: 56),
        ],
      ),
    );
  }
}
