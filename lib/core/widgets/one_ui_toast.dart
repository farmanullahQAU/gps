import 'package:flutter/material.dart';
import 'package:get/get.dart';

enum OneUiToastType { info, success, warning, error }

/// Authentic Samsung One UI 6/7 floating stadium-pill toast notification.
/// - Light Theme: Pure crisp White (#FFFFFF) floating pill with dark ink text and soft elevation shadow.
/// - Dark Theme: Elevated Dark Surface (#1C2638) floating pill with crisp white text and subtle rim.
class OneUiToast {
  static void show(
    String message, {
    String? title,
    OneUiToastType type = OneUiToastType.info,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    final context = Get.context;
    final isDark = context != null && Theme.of(context).brightness == Brightness.dark;

    // Samsung One UI native surface colors: pure White in light mode, elevated Dark in dark mode
    final Color bgColor = isDark ? const Color(0xFF1C2638) : Colors.white;
    final Color textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color subTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final Color borderColor = isDark
        ? const Color(0xFF2E3C54)
        : const Color(0xFFE2E8F0).withValues(alpha: 0.9);

    final Color iconColor;
    final IconData iconData;

    switch (type) {
      case OneUiToastType.success:
        iconColor = isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A);
        iconData = Icons.check_circle_rounded;
        break;
      case OneUiToastType.warning:
        iconColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
        iconData = Icons.info_rounded;
        break;
      case OneUiToastType.error:
        iconColor = isDark ? const Color(0xFFFB7185) : const Color(0xFFDC2626);
        iconData = Icons.error_rounded;
        break;
      case OneUiToastType.info:
        iconColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E3A8A);
        iconData = Icons.notifications_rounded;
        break;
    }

    if (Get.isSnackbarOpen) {
      Get.closeCurrentSnackbar();
    }

    final hasTitle = title != null && title.trim().isNotEmpty;

    Get.rawSnackbar(
      snackPosition: SnackPosition.BOTTOM,
      snackStyle: SnackStyle.FLOATING,
      backgroundColor: Colors.transparent,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 26),
      duration: duration,
      animationDuration: const Duration(milliseconds: 220),
      isDismissible: true,
      messageText: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor, width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.12),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, size: 16, color: iconColor),
              ),
              const SizedBox(width: 11),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasTitle)
                      Text(
                        title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          letterSpacing: -0.15,
                        ),
                      ),
                    Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasTitle ? subTextColor : textColor,
                        fontSize: hasTitle ? 12.0 : 12.8,
                        fontWeight: hasTitle ? FontWeight.w500 : FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
