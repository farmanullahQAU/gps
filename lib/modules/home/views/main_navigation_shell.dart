import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/staff_avatar.dart';
import '../../admin/admin_controller.dart';
import '../../auth/auth_controller.dart';
import '../../auth/views/verification_gate_view.dart';
import '../../pdf_reports/views/pdf_reports_view.dart';
import '../../settings/views/edit_profile_view.dart';
import '../../settings/views/settings_view.dart';
import '../../sync/sync_controller.dart';
import 'home_view.dart';

class MainNavigationController extends GetxController {
  final RxInt selectedIndex = 0.obs;

  void changeTab(int index) {
    selectedIndex.value = index.clamp(0, 2);
  }
}

/// Swiss/Editorial & Material 3 Adaptive Application Shell.
/// - Compact (< 600dp): Bottom NavigationBar
/// - Medium (600–839dp): Compact Left NavigationRail
/// - Expanded (>= 840dp): Extended Left NavigationRail
class MainNavigationShell extends StatelessWidget {
  const MainNavigationShell({super.key});

  @override
  Widget build(BuildContext context) {
    final navCtrl = Get.put(MainNavigationController());
    final adminCtrl = Get.find<AdminController>();
    final authCtrl = Get.find<AuthController>();
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);
    final muted = AppTheme.muted(context);
    final brand = AppTheme.brand(context);

    final sizeClass = Responsive.sizeClassOf(context);
    final useRail = sizeClass != WindowSizeClass.compact;
    final extendRail = sizeClass == WindowSizeClass.expanded;

    return Obx(() {
      final pages = const <Widget>[
        HomeView(),
        PdfReportsView(),
        SettingsView(showAppBar: false),
      ];

      if (!authCtrl.isEmailVerified || authCtrl.isSchoolPendingVerification.value) {
        return const VerificationGateView();
      }

      final index = navCtrl.selectedIndex.value.clamp(0, 2);
      final user = authCtrl.currentUser.value;
      final userName = (user?.name ?? '').trim().isEmpty ? 'Teacher' : user!.name;
      final roleLabel = (user?.isAdmin ?? false) ? 'HEAD TEACHER' : 'FORM MASTER';

      final mainContent = Column(
        children: [
          // Samsung One UI Seamless Top Header (blends into canvas, zero border clutter)
          SafeArea(
            bottom: false,
            left: !useRail,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.pagePadding(context),
                vertical: 10,
              ),
              child: Row(
                children: [
                  // Circular Profile Avatar (Taps to Edit Profile)
                  GestureDetector(
                    onTap: () => Get.to(() => const EditProfileView()),
                    child: StaffAvatar(
                      name: userName,
                      avatarUrl: user?.avatarUrl,
                      size: 38,
                      borderRadius: 19,
                      showVerifiedDot: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Calm One UI Title
                  Expanded(
                    child: Obx(() {
                      final sch = adminCtrl.school.value;
                      final title = index == 0
                          ? (sch?.name ?? 'MaktabFlow')
                          : (index == 1 ? 'pdf_reports'.tr : 'settings'.tr);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: headline,
                              letterSpacing: -0.35,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            index == 0 ? roleLabel : (sch?.name ?? 'MaktabFlow'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              color: muted,
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                  const SizedBox(width: 10),
                  const ShellAppBarActions(),
                ],
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(index: index, children: pages),
          ),
        ],
      );

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayStyle(context),
        child: Scaffold(
          backgroundColor: canvas,
          body: useRail
              ? Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: surface,
                        border: Border(right: BorderSide(color: border, width: 1)),
                      ),
                      child: SafeArea(
                        right: false,
                        child: NavigationRail(
                          selectedIndex: index,
                          extended: extendRail,
                          minWidth: 74,
                          minExtendedWidth: 210,
                          backgroundColor: surface,
                          indicatorColor: AppTheme.brandSoftBg(context),
                          indicatorShape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          labelType: extendRail
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          leading: Padding(
                            padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
                            child: extendRail
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: brand,
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'M',
                                          style: TextStyle(
                                            color: AppTheme.primaryCtaFg(context),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'MaktabFlow',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                          color: headline,
                                        ),
                                      ),
                                    ],
                                  )
                                : Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: brand,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      'M',
                                      style: TextStyle(
                                        color: AppTheme.primaryCtaFg(context),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                          ),
                          selectedIconTheme: IconThemeData(color: brand, size: 20),
                          unselectedIconTheme: IconThemeData(color: muted, size: 20),
                          selectedLabelTextStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: brand,
                          ),
                          unselectedLabelTextStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: muted,
                          ),
                          onDestinationSelected: (i) {
                            HapticFeedback.selectionClick();
                            navCtrl.changeTab(i);
                          },
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.grid_view_outlined),
                              selectedIcon: const Icon(Icons.grid_view_rounded),
                              label: Text('home'.tr),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.description_outlined),
                              selectedIcon: const Icon(Icons.description_rounded),
                              label: Text('pdf_reports'.tr),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.tune_outlined),
                              selectedIcon: const Icon(Icons.tune_rounded),
                              label: Text('settings'.tr),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(child: mainContent),
                  ],
                )
              : mainContent,
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (i) {
                    HapticFeedback.selectionClick();
                    navCtrl.changeTab(i);
                  },
                  backgroundColor: surface,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  height: 64,
                  indicatorColor: AppTheme.brandSoftBg(context),
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  destinations: [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined, size: 22, color: muted),
                      selectedIcon: Icon(Icons.home_rounded, size: 22, color: brand),
                      label: 'home'.tr,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.description_outlined, size: 21, color: muted),
                      selectedIcon: Icon(Icons.description_rounded, size: 21, color: brand),
                      label: 'pdf_reports'.tr,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings_outlined, size: 21, color: muted),
                      selectedIcon: Icon(Icons.settings_rounded, size: 21, color: brand),
                      label: 'settings'.tr,
                    ),
                  ],
                ),
        ),
      );
    });
  }
}

/// Minimalist Hairline Theme Toggle & Cloud Sync Utility Controls.
class ShellAppBarActions extends StatelessWidget {
  const ShellAppBarActions({super.key});

  @override
  Widget build(BuildContext context) {
    final syncCtrl = Get.find<SyncController>();
    final themeCtrl = Get.find<ThemeController>();
    final surface = AppTheme.surface(context);
    final headline = AppTheme.headline(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1-Tap Dark / Light Mode Circular Button
        Obx(() => Material(
              color: surface,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  themeCtrl.toggleTheme();
                },
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    themeCtrl.isDark.value ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                    size: 18,
                    color: headline,
                  ),
                ),
              ),
            )),
        const SizedBox(width: 8),
        Obx(() {
          final pending = syncCtrl.pendingCount.value;
          final syncing = syncCtrl.isSyncing.value;
          final isOnline = syncCtrl.isOnlineNetwork.value;
          final Color dotColor = !isOnline
              ? AppColors.warning
              : (pending > 0 ? AppColors.warning : AppColors.success);

          return _utilityButton(
            context: context,
            onTap: syncing ? () {} : () => syncCtrl.syncNow(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (syncing)
                  SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(strokeWidth: 1.6, color: headline),
                  )
                else
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                const SizedBox(width: 6),
                Text(
                  pending > 0 ? '$pending' : 'Sync',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: headline,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _utilityButton({required BuildContext context, required VoidCallback onTap, required Widget child}) {
    return Material(
      color: AppTheme.surface(context),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}
