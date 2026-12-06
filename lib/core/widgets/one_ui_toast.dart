import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum OneUiToastType { info, success, warning, error }

/// Samsung One UI inspired floating stadium-pill toast notification.
/// Replaces heavy full-width Material snackbar banners with a compact,
/// centered floating pill near the bottom of the screen.
class OneUiToast {
  static void show(
    String message, {
    String? title,
    OneUiToastType type = OneUiToastType.info,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    final context = Get.context;
    final isDark = context != null && Theme.of(context).brightness == Brightness.dark;

    final Color bgColor = isDark ? const Color(0xFF232F46) : const Color(0xFF1B2434);
    final Color iconColor;
    final IconData iconData;

    switch (type) {
      case OneUiToastType.success:
        iconColor = const Color(0xFF34D399);
        iconData = Icons.check_circle_rounded;
        break;
      case OneUiToastType.warning:
        iconColor = const Color(0xFFFBBF24);
        iconData = Icons.info_rounded;
        break;
      case OneUiToastType.error:
        iconColor = const Color(0xFFFB7185);
        iconData = Icons.error_rounded;
        break;
      case OneUiToastType.info:
        iconColor = const Color(0xFF60A5FA);
        iconData = Icons.notifications_rounded;
        break;
    }

    if (Get.isSnackbarOpen) {
      Get.closeCurrentSnackbar();
    }

    final displayText = (title != null && title.trim().isNotEmpty)
        ? '$title — $message'
        : message;

    Get.rawSnackbar(
      snackPosition: SnackPosition.BOTTOM,
      snackStyle: SnackStyle.FLOATING,
      backgroundColor: Colors.transparent,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      duration: duration,
      animationDuration: const Duration(milliseconds: 220),
      isDismissible: true,
      messageText: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.18),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(iconData, size: 18, color: iconColor),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  displayText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
