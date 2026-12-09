import 'package:flutter/material.dart';
import 'package:safishoe_app/core/widget/app_toast.dart';

/// Dashboard ke upar floating notification (naya assignment / return aane par).
void showStockNotification(
  BuildContext context, {
  required String title,
  required String subtitle,
  IconData icon = Icons.local_shipping_outlined,
  VoidCallback? onView,
}) {
  AppToast.info(
    subtitle,
    title: title,
    icon: icon,
    seconds: 8,
    actionLabel: onView == null ? null : 'View',
    onAction: onView,
  );
}
