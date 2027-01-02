import 'package:flutter/material.dart';

import 'package:safishoe_app/core/utils/responsive.dart';

/// Report screens ka common page layout.
///
/// Desktop / tablet: [top] widgets upar, [content] baqi poori height mein
/// (table / list apne aap scroll hoti hai).
///
/// Mobile: filters + cards + list ek hi vertical scroll mein — pehle yeh
/// Column + Expanded tha, to 4-5 filter dropdowns + cards poori screen kha
/// lete the aur list ko height hi nahi milti thi (neeche ka data nazar nahi
/// aata tha). Ab page scroll hota hai aur [content] ko kam-az-kam ek poori
/// screen ki height milti hai.
class ReportPage extends StatelessWidget {
  final List<Widget> top;
  final Widget content;

  const ReportPage({super.key, required this.top, required this.content});

  @override
  Widget build(BuildContext context) {
    if (!Responsive(context).isMobile) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [...top, Expanded(child: content)],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.hasBoundedHeight ? c.maxHeight : 600.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...top,
              SizedBox(height: h < 420 ? 420 : h - 24, child: content),
            ],
          ),
        );
      },
    );
  }
}
