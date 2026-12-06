import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../modules/sync/sync_controller.dart';

/// Wraps the application body to display an inDrive-style yellow native status bar
/// and slim offline banner whenever the device loses internet connectivity.
class OfflineStatusBarWrapper extends StatelessWidget {
  final Widget child;

  const OfflineStatusBarWrapper({super.key, required this.child});

  static const Color _offlineYellow = Color(0xFFFACC15); // Crisp high-visibility amber-yellow
  static const Color _offlineInk = Color(0xFF1E293B);    // Deep slate for sharp contrast

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<SyncController>()) {
      return child;
    }

    final syncCtrl = Get.find<SyncController>();

    return Obx(() {
      final isOffline = !syncCtrl.isOnlineNetwork.value;
      final pending = syncCtrl.pendingCount.value;

      final overlayStyle = isOffline
          ? const SystemUiOverlayStyle(
              statusBarColor: _offlineYellow,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.dark,
            )
          : const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.dark,
            );

      // Update native system chrome immediately so Android status bar icons flip cleanly.
      SystemChrome.setSystemUIOverlayStyle(overlayStyle);

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: isOffline
                  ? Material(
                      color: _offlineYellow,
                      child: SafeArea(
                        bottom: false,
                        child: Container(
                          width: double.infinity,
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: _offlineYellow,
                            border: Border(
                              bottom: BorderSide(
                                color: const Color(0xFFCA8A04).withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.wifi_off_rounded,
                                size: 13.5,
                                color: _offlineInk,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  pending > 0
                                      ? 'No internet connection • $pending pending'
                                      : 'No internet connection • Working offline',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _offlineInk,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: isOffline
                  ? MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: child,
                    )
                  : child,
            ),
          ],
        ),
      );
    });
  }
}
