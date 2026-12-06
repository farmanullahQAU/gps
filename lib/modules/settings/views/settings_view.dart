import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:upgrader/upgrader.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_translations.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../core/services/database_backup_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/staff_avatar.dart';
import '../../admin/admin_controller.dart';
import '../../admin/views/admin_setup_view.dart';
import '../../attendance/attendance_controller.dart';
import '../../auth/auth_controller.dart';
import '../../auth/views/login_view.dart';
import '../../qr_scanner/qr_scanner_controller.dart';
import '../../sync/sync_controller.dart';
import '../../sync/views/sync_dashboard_view.dart';
import 'edit_profile_view.dart';

/// Swiss/Editorial & Material 3 Adaptive Settings View.
class SettingsView extends StatelessWidget {
  final bool showAppBar;
  const SettingsView({super.key, this.showAppBar = true});

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    final adminCtrl = Get.find<AdminController>();
    final syncCtrl = Get.find<SyncController>();
    final localeCtrl = Get.find<LocaleController>();
    final themeCtrl = Get.find<ThemeController>();
    final qrCtrl = Get.isRegistered<QrScannerController>() ? Get.find<QrScannerController>() : null;

    final bgColor = AppTheme.canvas(context);
    final cardColor = AppTheme.surface(context);
    final borderColor = AppTheme.bentoBorder(context);
    final dividerColor = AppTheme.divider(context);
    final textPrimary = AppTheme.headline(context);
    final textSecondary = AppTheme.muted(context);
    final brand = AppTheme.brand(context);
    final gutter = Responsive.pagePadding(context);

    BoxDecoration m3Card() => BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(22),
        );

    return Scaffold(
      backgroundColor: bgColor,
      appBar: showAppBar
          ? AppBar(
              title: Text(
                'settings'.tr,
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: textPrimary),
              ),
              backgroundColor: cardColor,
              foregroundColor: textPrimary,
              elevation: 0,
            )
          : null,
      body: Obx(() {
        final user = authCtrl.currentUser.value;
        final isAdmin = user?.isAdmin ?? false;
        final name = (user?.name ?? '').trim().isEmpty ? 'Faculty Member' : user!.name;
        final designation = user?.designation ?? (isAdmin ? 'School Administrator' : 'Faculty / Teacher');
        final sch = adminCtrl.school.value;
        final pendingSync = syncCtrl.pendingCount.value;

        return AdaptiveContentContainer(
          maxWidth: 840,
          child: ListView(
            padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
            children: [
              // 1. Profile & Institution Panel
              Container(
                decoration: m3Card(),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => Get.to(() => const EditProfileView()),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          StaffAvatar(
                            name: name,
                            avatarUrl: user?.avatarUrl,
                            size: 48,
                            borderRadius: 14,
                            showVerifiedDot: true,
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: textPrimary,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isAdmin
                                            ? const Color(0xFFFEF3C7)
                                            : AppTheme.brandSoftBg(context),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isAdmin ? 'ADMIN' : 'FACULTY',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: isAdmin ? const Color(0xFF92400E) : brand,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  designation,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.brandSoftBg(context),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Edit',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: dividerColor),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.school_outlined, size: 16, color: brand),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sch?.name ?? 'School Management System',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        if (sch?.code != null && sch!.code.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: borderColor),
                            ),
                            child: Text(
                              sch.code,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 2. Material 3 Appearance & Preferences Section
            _sectionHeader('APPEARANCE & PREFERENCES', textSecondary),
            const SizedBox(height: 8),
            Container(
              decoration: m3Card(),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(
                      themeCtrl.isDark.value ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                      AppColors.primary,
                    ),
                    title: Text(
                      'Dark Theme',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      themeCtrl.isDark.value ? 'Dark appearance active' : 'Light appearance active',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: Switch.adaptive(
                      value: themeCtrl.isDark.value,
                      activeTrackColor: AppColors.primary,
                      onChanged: (_) => themeCtrl.toggleTheme(),
                    ),
                  ),
                  Divider(height: 1, indent: 58, color: dividerColor),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.translate_rounded, AppColors.primary),
                    title: Text(
                      'Language / زبان',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      localeCtrl.isUrdu.value ? 'اردو (Urdu)' : 'English',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: Switch.adaptive(
                      value: localeCtrl.isUrdu.value,
                      activeTrackColor: AppColors.primary,
                      onChanged: (_) => localeCtrl.toggleLanguage(),
                    ),
                  ),
                  if (qrCtrl != null) ...[
                    Divider(height: 1, indent: 58, color: dividerColor),
                    Obx(() => ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                          leading: _iconBadge(Icons.qr_code_scanner_rounded, AppColors.primary),
                          title: Text(
                            'Auto-Scan Next Student',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                          ),
                          subtitle: Text(
                            'Continuous QR roll-call scanning',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          ),
                          trailing: Switch.adaptive(
                            value: qrCtrl.autoScanNext.value,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) => qrCtrl.toggleAutoScanNext(val),
                          ),
                        )),
                  ],
                  Obx(() {
                    if (!authCtrl.isBiometricSupported.value) {
                      return const SizedBox.shrink();
                    }
                    final isEnabled = authCtrl.isBiometricEnabled.value;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Divider(height: 1, indent: 58, color: dividerColor),
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                          leading: _iconBadge(Icons.fingerprint_rounded, const Color(0xFF0D9488)),
                          title: Text(
                            'Biometric App Lock',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                          ),
                          subtitle: Text(
                            'Unlock with Fingerprint or Face ID',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          ),
                          trailing: Switch.adaptive(
                            value: isEnabled,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) async {
                              if (val) {
                                final ok = await BiometricAuthService.authenticate(
                                  reason: 'Confirm biometrics to enable App Lock',
                                );
                                if (ok) {
                                  await BiometricAuthService.setBiometricEnabled(
                                    true,
                                    userId: user?.id,
                                    name: user?.name,
                                    role: user?.role,
                                  );
                                  await authCtrl.checkBiometricStatus();
                                  Get.snackbar(
                                    'Biometric Lock Enabled',
                                    'You can now unlock the app using Fingerprint / Face.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                }
                              } else {
                                await BiometricAuthService.setBiometricEnabled(false);
                                await authCtrl.checkBiometricStatus();
                                Get.snackbar(
                                  'Biometric Lock Disabled',
                                  'Biometric app lock is now off.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 3. Material 3 Data, Sync & Notifications Section
            _sectionHeader('DATA, SYNC & NOTIFICATIONS', textSecondary),
            const SizedBox(height: 8),
            Container(
              decoration: m3Card(),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.cloud_sync_outlined, AppColors.primary),
                    title: Text(
                      'Cloud Sync & Outbox',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      pendingSync > 0 ? '$pendingSync offline changes queued' : 'All records synced with cloud',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: pendingSync > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$pendingSync',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          )
                        : Icon(Icons.chevron_right_rounded, size: 19, color: textSecondary),
                    onTap: () => Get.to(() => const SyncDashboardView()),
                  ),
                  Divider(height: 1, indent: 58, color: dividerColor),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.cloud_download_outlined, const Color(0xFF0F766E)),
                    title: Text(
                      'Export School Data',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      'Export & restore school database archive',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, size: 19, color: textSecondary),
                    onTap: () => DatabaseBackupService.instance.showBackupRestoreModal(
                      context,
                      db: adminCtrl.studentRepository.db,
                      schoolId: user?.schoolId,
                      onRestored: () async {
                        await adminCtrl.loadAllAdminData();
                        if (Get.isRegistered<AttendanceController>()) {
                          await Get.find<AttendanceController>().loadClasses();
                        }
                      },
                    ),
                  ),
                  Divider(height: 1, indent: 58, color: dividerColor),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.notifications_active_outlined, const Color(0xFF7C3AED)),
                    title: Text(
                      'Push Notifications (FCM)',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      'Real-time leave & attendance alerts',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: Icon(Icons.copy_rounded, size: 17, color: textSecondary),
                    onTap: () async {
                      final token = NotificationService.instance.fcmToken;
                      if (token == null || token.isEmpty) {
                        final granted = await NotificationService.instance.requestNotificationPermission();
                        if (!granted) {
                          Get.snackbar(
                            'Notifications Disabled',
                            'Please allow notification permissions in your device settings.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                          return;
                        }
                      }
                      final activeToken = NotificationService.instance.fcmToken;
                      if (activeToken == null || activeToken.isEmpty) {
                        Get.snackbar(
                          'Token Not Ready',
                          'Google Play Services is registering device token. Please ensure Internet is active.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                        return;
                      }
                      Clipboard.setData(ClipboardData(text: activeToken));
                      Get.defaultDialog(
                        title: 'Device Registration Token',
                        titleStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textPrimary),
                        backgroundColor: cardColor,
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'This token uniquely identifies your phone for Firebase push messages:',
                              style: TextStyle(fontSize: 12, color: textSecondary),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: bgColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor),
                              ),
                              child: SelectableText(
                                activeToken,
                                style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: textPrimary),
                              ),
                            ),
                          ],
                        ),
                        textConfirm: 'Copy Token',
                        confirmTextColor: Colors.white,
                        buttonColor: AppColors.primary,
                        onConfirm: () {
                          Clipboard.setData(ClipboardData(text: activeToken));
                          Get.back();
                          Get.snackbar(
                            'Copied to Clipboard',
                            'FCM token copied!',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),

            if (isAdmin) ...[
              const SizedBox(height: 18),
              _sectionHeader('ADMINISTRATION', textSecondary),
              const SizedBox(height: 8),
              Container(
                decoration: m3Card(),
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: _iconBadge(Icons.admin_panel_settings_outlined, const Color(0xFFD97706)),
                      title: Text(
                        'School Admin Hub',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                      ),
                      subtitle: Text(
                        'Classes, staff directory, holidays & approvals',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, size: 19, color: textSecondary),
                      onTap: () async {
                        await adminCtrl.loadAllAdminData();
                        Get.to(() => const AdminSetupView());
                      },
                    ),
                    Divider(height: 1, indent: 58, color: dividerColor),
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: _iconBadge(Icons.cloud_download_outlined, AppColors.primary),
                      title: Text(
                        'Export All School Data',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                      ),
                      subtitle: Text(
                        'Full institutional database backup',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, size: 19, color: textSecondary),
                      onTap: () => DatabaseBackupService.instance.showBackupRestoreModal(
                        context,
                        db: adminCtrl.studentRepository.db,
                        schoolId: user?.schoolId,
                        onRestored: () async {
                          await adminCtrl.loadAllAdminData();
                          if (Get.isRegistered<AttendanceController>()) {
                            await Get.find<AttendanceController>().loadClasses();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 18),

            // 4. Account & App Section
            _sectionHeader('ACCOUNT & APP', textSecondary),
            const SizedBox(height: 8),
            Container(
              decoration: m3Card(),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.system_update_outlined, brand),
                    title: Text(
                      'Check for Updates',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
                    ),
                    subtitle: Text(
                      'Verify latest MaktabFlow release',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, size: 19, color: textSecondary),
                    onTap: () => _checkForUpdates(context),
                  ),
                  Divider(height: 1, indent: 58, color: dividerColor),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: _iconBadge(Icons.logout_rounded, AppColors.absent),
                    title: const Text(
                      'Sign Out',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.absent),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.absent),
                    onTap: () async {
                      await authCtrl.logout();
                      Get.offAll(() => const LoginView());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        );
      }),
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    HapticFeedback.selectionClick();
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    try {
      final upgrader = Upgrader(
        storeController: UpgraderStoreController(
          onAndroid: () => UpgraderAppcastStore(
            appcastURL: 'https://maktabflow.com/appcast.xml',
          ),
        ),
      );
      await upgrader.initialize();
      if (Get.isDialogOpen ?? false) Get.back();

      if (upgrader.isUpdateAvailable()) {
        final storeVersion = upgrader.currentAppStoreVersion ?? 'Latest';
        final notes = (upgrader.releaseNotes ?? '').trim();
        final urlStr = upgrader.currentAppStoreListingURL ?? 'https://maktabflow.com';

        await Get.dialog(
          AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              'Update Available (v$storeVersion)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: Text(
              notes.isNotEmpty
                  ? notes
                  : 'A newer version of MaktabFlow is available. Download and install the latest APK to stay up to date.',
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(),
                child: const Text('Later'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('Update Now'),
                onPressed: () async {
                  Get.back();
                  final uri = Uri.tryParse(urlStr);
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            ],
          ),
        );
      } else {
        final installed = upgrader.currentInstalledVersion ?? '';
        Get.snackbar(
          'Up to Date',
          installed.isNotEmpty
              ? 'You are running the latest version of MaktabFlow (v$installed).'
              : 'You are running the latest version of MaktabFlow.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      if (Get.isDialogOpen ?? false) Get.back();
      Get.snackbar(
        'Update Check Failed',
        'Could not reach maktabflow.com. Please check your internet connection.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Widget _iconBadge(IconData icon, Color color) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }

  Widget _sectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
