import 'package:safishoe_app/core/color/app_color.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';

/// Har screen ke header ka common "Refresh" icon. Click par [onRefresh]
/// chalta hai (data dobara load); agar wo Future return kare to tab tak icon
/// ki jagah chhota spinner dikhta hai taake pata chale kaam ho raha hai.
class RefreshIconButton extends StatefulWidget {
  final FutureOr<void> Function() onRefresh;
  final String tooltip;

  const RefreshIconButton({
    super.key,
    required this.onRefresh,
    this.tooltip = 'Refresh',
  });

  @override
  State<RefreshIconButton> createState() => _RefreshIconButtonState();
}

class _RefreshIconButtonState extends State<RefreshIconButton> {
  bool _busy = false;

  Future<void> _tap() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRefresh();
    } finally {
      // Chhota sa minimum spinner — instant refresh par bhi click ka feedback dikhe.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: _busy ? null : _tap,
      tooltip: widget.tooltip,
      color: AppColors.lightPrimary,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const AppIcon(AppIcons.refresh, size: 18),
    );
  }
}
