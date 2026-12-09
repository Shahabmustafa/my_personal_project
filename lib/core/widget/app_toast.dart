import 'package:flutter/material.dart';
import 'package:safishoe_app/core/color/app_color.dart';
import 'package:toastification/toastification.dart';

/// App ke saare chhote messages: upar daayein (phone par upar beech) wala card.
/// Context nahi chahiye — `main` mein `ToastificationWrapper` laga hai.
class AppToast {
  AppToast._();

  static const _navy = AppColors.lightPrimary;
  static const _muted = Color(0xFF6B7280);
  static const _line = Color(0xFFE7E9F0);

  static void success(String message) => _show(
    ToastificationType.success,
    'Success',
    message,
    color: const Color(0xFF16A34A),
    icon: Icons.check_circle_rounded,
  );

  static void error(String message) => _show(
    ToastificationType.error,
    'Error',
    message,
    color: const Color(0xFFDC2626),
    icon: Icons.error_rounded,
    seconds: 5,
  );

  static void warning(String message, {int seconds = 4}) => _show(
    ToastificationType.warning,
    'Warning',
    message,
    color: const Color(0xFFD97706),
    icon: Icons.warning_amber_rounded,
    seconds: seconds,
  );

  /// Ittila, chahe to button ke saath (jaise "View").
  static void info(
    String message, {
    String title = 'Info',
    IconData icon = Icons.info_rounded,
    String? actionLabel,
    VoidCallback? onAction,
    int seconds = 4,
  }) => _show(
    ToastificationType.info,
    title,
    message,
    color: _navy,
    icon: icon,
    seconds: seconds,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static ToastificationItem? _last;
  static String? _lastKey;
  static DateTime _lastAt = DateTime(0);

  static void _show(
    ToastificationType type,
    String title,
    String message, {
    required Color color,
    required IconData icon,
    int seconds = 3,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    // Wahi message bar bar aaye to dher na bane.
    final key = '$title|$message';
    final now = DateTime.now();
    if (key == _lastKey) {
      // Abhi abhi dikha hai to dobara nahi; warna purana hata kar naya.
      if (now.difference(_lastAt) < const Duration(milliseconds: 1200)) return;
      if (_last != null) {
        toastification.dismiss(_last!, showRemoveAnimation: false);
      }
    }
    _lastKey = key;
    _lastAt = now;

    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final isPhone = view.physicalSize.width / view.devicePixelRatio < 600;

    late final ToastificationItem item;
    item = toastification.show(
      type: type,
      style: ToastificationStyle.flat,
      alignment: isPhone ? Alignment.topCenter : Alignment.topRight,
      autoCloseDuration: Duration(seconds: seconds),
      animationDuration: const Duration(milliseconds: 250),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: _navy,
        ),
      ),
      description: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.isNotEmpty)
            Text(
              message,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: _muted,
              ),
            ),
          if (actionLabel != null)
            TextButton(
              onPressed: () {
                toastification.dismiss(item);
                onAction?.call();
              },
              style: TextButton.styleFrom(
                foregroundColor: _navy,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                alignment: Alignment.centerLeft,
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      primaryColor: color,
      backgroundColor: Colors.white,
      foregroundColor: _navy,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F0B1B3A),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
      showProgressBar: true,
      progressBarTheme: ProgressIndicatorThemeData(
        color: color,
        linearTrackColor: color.withValues(alpha: 0.12),
        linearMinHeight: 3,
      ),
      pauseOnHover: true,
      dragToClose: true,
    );
    _last = item;
  }
}
