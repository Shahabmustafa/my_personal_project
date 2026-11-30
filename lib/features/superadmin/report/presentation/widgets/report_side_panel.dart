import 'package:flutter/material.dart';

/// Report ki detail right side se slide hone wale panel mein kholta hai —
/// poori height; bahar tap karne par band.
Future<void> showReportSidePanel(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 680,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0x33101223),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) {
      final screenWidth = MediaQuery.sizeOf(context).width;
      // Chhoti screen par poori width; bari par peeche thori jagah rehti hai.
      final width = screenWidth < 720
          ? screenWidth
          : maxWidth.clamp(0.0, screenWidth - 80);
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: const Color(0xFFF7F8FC),
          elevation: 12,
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: SafeArea(child: builder(context)),
          ),
        ),
      );
    },
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOut),
      ),
      child: child,
    ),
  );
}
