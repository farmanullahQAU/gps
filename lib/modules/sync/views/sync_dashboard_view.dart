import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/sync_repository.dart';
import '../sync_controller.dart';

/// Clean, user-friendly Cloud Sync & Backup Status page.
/// Presents synchronization status and pending updates in plain language without technical jargon.
class SyncDashboardView extends StatelessWidget {
  const SyncDashboardView({super.key});

  static const _kBorder = Color(0xFFE2E8F0);
  static const _kSurface = Color(0xFFF8FAFC);
  static const _kDark = Color(0xFF0F172A);
  static const _kMuted = Color(0xFF64748B);

  String _friendlyTableName(String table) {
    switch (table) {
      case 'attendance_records':
        return 'Attendance Record';
      case 'students':
        return 'Student Profile';
      case 'student_extended_info':
        return 'Student Certificate & Details';
      case 'users':
        return 'Staff Profile';
      case 'teacher_goshwara_profiles':
        return 'Staff Service Record';
      case 'school_settings':
        return 'School Settings';
      case 'schools':
        return 'School Information';
      case 'classes':
      case 'sections':
        return 'Class & Section';
      case 'attendance_sessions':
        return 'Daily Register Lock';
      case 'correction_requests':
        return 'Correction Request';
      default:
        return 'School Record';
    }
  }

  String _friendlyAction(String op) {
    switch (op.toUpperCase()) {
      case 'INSERT':
        return 'Added';
      case 'UPDATE':
        return 'Updated';
      case 'DELETE':
        return 'Removed';
      default:
        return 'Saved';
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SyncController>();
    final canvas = AppTheme.canvas(context);
    final surface = AppTheme.surface(context);
    final border = AppTheme.bentoBorder(context);
    final headline = AppTheme.headline(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(
        title: Text(
          'Cloud Sync & Backup',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: headline),
        ),
        backgroundColor: surface,
        foregroundColor: headline,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: canvas,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.refresh_rounded, size: 18, color: headline),
            ),
            tooltip: 'Refresh Status',
            onPressed: () => controller.refreshQueueAndConflicts(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: surface,
            border: Border(top: BorderSide(color: border)),
          ),
          child: Obx(() {
            final isSyncing = controller.isSyncing.value;
            return SizedBox(
              height: 46,
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryCtaBg(context),
                  foregroundColor: AppTheme.primaryCtaFg(context),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                ),
                onPressed: isSyncing ? null : () => controller.syncNow(silent: false),
                icon: isSyncing
                    ? SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(color: AppTheme.primaryCtaFg(context), strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded, size: 19),
                label: Text(
                  isSyncing ? 'Syncing Data...' : 'Sync Now',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            );
          }),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          // 1. Clean Hero Status Card
          Obx(() {
            final pending = controller.pendingCount.value;
            final isSyncing = controller.isSyncing.value;
            final isOnline = controller.isOnlineNetwork.value;
            final status = controller.status.value;

            Color accent = const Color(0xFF15803D);
            Color tint = const Color(0xFFF0FDF4);
            IconData icon = Icons.cloud_done_rounded;
            String title = 'All Records Up to Date';
            String subtitle = 'Your school records are safely backed up to the cloud.';

            if (isSyncing) {
              accent = const Color(0xFF0369A1);
              tint = const Color(0xFFE0F2FE);
              icon = Icons.sync_rounded;
              title = 'Syncing School Records...';
              subtitle = 'Updating attendance, students, and staff information.';
            } else if (!isOnline || status == SyncStatus.offline) {
              accent = const Color(0xFFB45309);
              tint = const Color(0xFFFEF3C7);
              icon = Icons.cloud_off_rounded;
              title = 'Working Offline';
              subtitle = pending > 0
                  ? '$pending update(s) saved on this device and will sync automatically when online.'
                  : 'All data is available offline. Updates will sync when internet returns.';
            } else if (pending > 0) {
              accent = const Color(0xFFB45309);
              tint = const Color(0xFFFEF3C7);
              icon = Icons.cloud_upload_outlined;
              title = '$pending Pending Update(s)';
              subtitle = 'Waiting to finish uploading to cloud backup.';
            }

            return Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kBorder),
              ),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                    child: Icon(icon, size: 28, color: accent),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _kDark),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: _kMuted, height: 1.35),
                    textAlign: TextAlign.center,
                  ),
                  if (controller.lastSyncedAt.value != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _kSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _kBorder),
                      ),
                      child: Text(
                        'Last synced: ${DateFormat('hh:mm a, dd MMM').format(controller.lastSyncedAt.value!)}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _kMuted),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),

          const SizedBox(height: 16),

          // 2. Conflicts (only if any)
          Obx(() {
            if (controller.conflicts.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NEEDS REVIEW (${controller.conflicts.length})',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(height: 8),
                ...controller.conflicts.map(
                  (c) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, color: Color(0xFFDC2626), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_friendlyTableName(c.tableName)} • ${c.date}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _kDark),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'A newer version of this record was saved from another device.',
                                style: TextStyle(fontSize: 11.5, color: _kMuted),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => controller.resolveConflict(c.id, 'resolved_accept_server'),
                          child: const Text('Dismiss', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            );
          }),

          // 3. Pending / Recent Updates
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PENDING UPDATES',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: _kMuted,
                ),
              ),
              Obx(() {
                final hasFailed = controller.queueItems.any((e) => e.status == 'failed');
                if (!hasFailed) return const SizedBox.shrink();
                return TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.replay_rounded, size: 14),
                  label: const Text('Retry All', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  onPressed: () => controller.retryFailedOperations(),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),

          Obx(() {
            if (controller.queueItems.isEmpty) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _kBorder),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_outline_rounded, size: 18, color: Color(0xFF16A34A)),
                    SizedBox(width: 8),
                    Text(
                      'No pending updates. Everything is backed up.',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _kMuted),
                    ),
                  ],
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _kBorder),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: controller.queueItems.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 48, color: Color(0xFFF1F5F9)),
                itemBuilder: (ctx, i) {
                  final item = controller.queueItems[i];
                  final isFailed = item.status == 'failed';
                  final created = DateTime.fromMillisecondsSinceEpoch(item.createdAt);
                  final timeLabel = DateFormat('hh:mm a').format(created);

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isFailed ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            isFailed ? Icons.warning_amber_rounded : Icons.schedule_rounded,
                            size: 17,
                            color: isFailed ? const Color(0xFFDC2626) : const Color(0xFFB45309),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_friendlyTableName(item.targetTable)} ${_friendlyAction(item.operation)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _kDark),
                              ),
                              const SizedBox(height: 1.5),
                              Text(
                                isFailed ? 'Could not upload yet • Tap Retry All' : 'Queued at $timeLabel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isFailed ? const Color(0xFFDC2626) : _kMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isFailed ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isFailed ? 'Retry' : 'Queued',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isFailed ? const Color(0xFFB91C1C) : _kMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          }),

          const SizedBox(height: 14),

          // 4. Subtle Auto-Sync Info Footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: _kBorder),
            ),
            child: const Row(
              children: [
                Icon(Icons.bolt_rounded, size: 16, color: AppColors.primaryDark),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Changes sync automatically in the background whenever internet is available.',
                    style: TextStyle(fontSize: 11.5, color: _kMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
