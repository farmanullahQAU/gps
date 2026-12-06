import 'dart:async';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../core/database/app_database.dart';
import '../../data/repositories/sync_repository.dart';
import '../attendance/attendance_controller.dart';
import '../admin/admin_controller.dart';
import '../auth/auth_controller.dart';
import '../students/students_controller.dart';

/// Firebase-Grade Offline & Cloud Sync Controller
/// 
/// Operates on a seamless Local-First + Transparent Cloud Sync paradigm:
/// 1. Instant optimistic local writes (0ms lag in Drift SQLite).
/// 2. Micro-debounced automatic background push to Cloudflare D1 (no user intervention required).
/// 3. Automatic silent sync upon network reconnect (via connectivity_plus).
/// 4. App lifecycle resume re-sync (WidgetsBindingObserver).
/// 5. Graceful offline queuing without intrusive modal errors.
class SyncController extends GetxController with WidgetsBindingObserver {
  final SyncRepository syncRepository;

  SyncController(this.syncRepository);

  final RxInt pendingCount = 0.obs;
  final RxBool isSyncing = false.obs;
  final Rx<SyncStatus> status = SyncStatus.idle.obs;
  final RxString lastSyncMessage = 'All records stored locally in SQLite'.obs;
  final Rx<DateTime?> lastSyncedAt = Rx<DateTime?>(null);
  final RxBool isOnlineNetwork = true.obs;

  final RxList<SyncQueueData> queueItems = <SyncQueueData>[].obs;
  final RxList<SyncConflictModel> conflicts = <SyncConflictModel>[].obs;

  StreamSubscription? _sub;
  StreamSubscription? _connectivitySub;
  Timer? _autoSyncTimer;
  Timer? _debounceTimer;
  Timer? _jitterTimer;
  final Random _rng = Random();
  bool _hasPendingSyncRequest = false;
  bool _pendingRequestNeedsPull = false;
  DateTime? _lastPullTime;
  DateTime? _lastFailureAt;
  int _consecutiveFailures = 0;
  bool _shownAuthExpiredWarning = false;

  /// Cooldown between automatic delta pulls on app resume / network reconnect (30 minutes)
  /// so brief app switches or network blips never spam Cloudflare D1 reads.
  static const Duration _minResumePullInterval = Duration(minutes: 30);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);

    // Wire repository callback to this controller's debounce engine
    syncRepository.onMutationEnqueued = notifyMutation;

    _sub = syncRepository.watchPendingCount().listen((count) {
      pendingCount.value = count;
      if (count == 0 && status.value != SyncStatus.syncing) {
        status.value = SyncStatus.success;
      } else if (count > 0 && status.value != SyncStatus.syncing) {
        status.value = isOnlineNetwork.value ? SyncStatus.idle : SyncStatus.offline;
      }
      refreshQueueAndConflicts();
    });

    refreshQueueAndConflicts();

    // Check initial connectivity state immediately on startup
    Connectivity().checkConnectivity().then((List<ConnectivityResult> results) {
      final isConnected = results.any((r) => r != ConnectivityResult.none);
      isOnlineNetwork.value = isConnected;
      if (!isConnected && pendingCount.value > 0) {
        status.value = SyncStatus.offline;
      }
    });

    // Listen to real-time network connectivity changes (important for rural areas)
    _connectivitySub = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final isConnected = results.any((r) => r != ConnectivityResult.none);
      final wasOffline = !isOnlineNetwork.value;
      isOnlineNetwork.value = isConnected;
      if (isConnected && wasOffline) {
        _consecutiveFailures = 0;
        // Flush any queued offline mutations immediately on reconnect;
        // only pull delta if the 30-minute cooldown has elapsed.
        final shouldPull = _shouldResumePull();
        if (pendingCount.value > 0 || shouldPull) {
          syncNow(silent: true, pushOnly: !shouldPull);
        }
      } else if (!isConnected) {
        if (pendingCount.value > 0) {
          status.value = SyncStatus.offline;
        }
      }
    });

    // Event-Driven Outbox Retry Only (Zero Idle Polling!):
    // If the app is left open and idle with pendingCount == 0, ZERO network calls are made.
    // Only if there are unpushed local mutations waiting in SQLite outbox (e.g. after a brief
    // rural network drop), retry pushing them every 3 minutes with pushOnly: true.
    _autoSyncTimer = Timer.periodic(const Duration(minutes: 3), (_) {
      if (!isSyncing.value && isOnlineNetwork.value && pendingCount.value > 0) {
        syncNow(silent: true, pushOnly: true);
      }
    });

    // Trigger an initial silent delta sync on launch
    Future.delayed(const Duration(milliseconds: 600), () {
      syncNow(silent: true);
    });
  }

  bool _shouldResumePull() {
    if (_lastPullTime == null) return true;
    return DateTime.now().difference(_lastPullTime!) >= _minResumePullInterval;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Guard: skip if not authenticated yet
      if (!Get.isRegistered<AuthController>()) return;
      final auth = Get.find<AuthController>();
      if (auth.currentUser.value?.schoolId == null) return;

      // When returning to foreground, push pending local mutations immediately,
      // and only pull from D1 if at least 30 minutes have passed since last pull.
      final shouldPull = _shouldResumePull();
      if (pendingCount.value > 0 || shouldPull) {
        syncNow(silent: true, pushOnly: !shouldPull);
      }
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    syncRepository.onMutationEnqueued = null;
    _connectivitySub?.cancel();
    _debounceTimer?.cancel();
    _jitterTimer?.cancel();
    _sub?.cancel();
    _autoSyncTimer?.cancel();
    super.onClose();
  }

  /// Coalesced Write-Through Outbox Flush:
  /// Debounces rapid client mutations (e.g. a teacher marking 30 students in a row)
  /// by 1500ms and flushes all pending mutations in a SINGLE batch POST to Cloudflare D1
  /// without triggering redundant 12-table pull queries on every tap.
  void notifyMutation({Duration debounce = const Duration(milliseconds: 1500)}) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      if (isSyncing.value) {
        _hasPendingSyncRequest = true;
      } else {
        syncNow(silent: true, pushOnly: true);
      }
    });
  }

  /// Jittered Pull for FCM Broadcasts:
  /// Spreads incoming push-triggered pulls randomly over 1–5 seconds so a school-wide
  /// notification never causes a thundering herd against Cloudflare D1.
  void scheduleJitteredPull() {
    if (_jitterTimer?.isActive ?? false) return;
    final delayMs = 1000 + _rng.nextInt(4000);
    _jitterTimer = Timer(Duration(milliseconds: delayMs), () {
      syncNow(silent: true);
    });
  }

  Future<void> refreshQueueAndConflicts() async {
    final items = await syncRepository.getAllQueueItems(limit: 100);
    queueItems.assignAll(items);
    pendingCount.value = items
        .where((e) => (e.status == 'pending' || e.status == 'failed') && e.retryCount < 10)
        .length;
    conflicts.assignAll(await syncRepository.getUnresolvedConflicts());
  }

  Future<void> retryFailedOperations() async {
    _consecutiveFailures = 0;
    await syncRepository.resetFailedItems();
    await refreshQueueAndConflicts();
    await syncNow();
  }

  Future<void> resolveConflict(String conflictId, String resolution) async {
    await syncRepository.resolveConflict(conflictId, resolution);
    await refreshQueueAndConflicts();
    Get.snackbar('Conflict Resolved', 'Sync conflict marked as $resolution.');
  }

  bool _pendingRequestExplicit = false;

  Future<void> syncNow({
    bool silent = false,
    bool forceFull = false,
    bool pushOnly = false,
  }) async {
    if (isSyncing.value) {
      _hasPendingSyncRequest = true;
      if (!pushOnly) _pendingRequestNeedsPull = true;
      if (!silent) _pendingRequestExplicit = true;
      return;
    }

    // Exponential backoff with random jitter for flaky rural 2G/3G networks or backend outages
    if (silent && _consecutiveFailures >= 3 && _lastFailureAt != null) {
      final baseSeconds = (1 << _consecutiveFailures.clamp(1, 6)) * 5;
      final jitterSeconds = _rng.nextInt((baseSeconds * 0.25).ceil().clamp(1, 30));
      if (DateTime.now().difference(_lastFailureAt!).inSeconds < (baseSeconds + jitterSeconds)) {
        return;
      }
    }

    try {
      isSyncing.value = true;
      status.value = SyncStatus.syncing;
      lastSyncMessage.value = 'Synchronizing with Cloudflare D1...';

      final auth = Get.find<AuthController>();
      final schoolId = auth.currentUser.value?.schoolId;
      if (schoolId == null || schoolId.isEmpty) {
        status.value = SyncStatus.idle;
        return;
      }

      if (!silent) {
        await syncRepository.resetFailedItems();
      }

      final pushed = await syncRepository.pushPending();
      final uploadedMedia = await syncRepository.syncPendingLocalMedia(schoolId);
      int pulled = 0;
      if (!pushOnly || forceFull) {
        pulled = await syncRepository.pullLatest(schoolId, forceFull: forceFull);
        _lastPullTime = DateTime.now();
      }
      if (pushed > 0) {
        await syncRepository.purgeCompleted();
      }
      await refreshQueueAndConflicts();

      // Only reload UI controllers when remote data changed or media URLs were upgraded
      // (avoid unnecessary SQLite reloads on plain optimistic pushOnly writes).
      if (uploadedMedia > 0 || pulled > 0 || forceFull) {
        await auth.loadCachedSession();
        if (Get.isRegistered<AttendanceController>()) {
          final attCtrl = Get.find<AttendanceController>();
          if (attCtrl.classesList.isEmpty) {
            await attCtrl.loadClasses();
          } else {
            await attCtrl.loadStudentsAndAttendance();
          }
        }
        if (Get.isRegistered<StudentsController>()) {
          await Get.find<StudentsController>().loadStudents();
        }
        if (Get.isRegistered<AdminController>()) {
          await Get.find<AdminController>().loadAllAdminData();
        }
      }

      _consecutiveFailures = 0;
      _lastFailureAt = null;
      lastSyncedAt.value = DateTime.now();
      status.value = pendingCount.value == 0 ? SyncStatus.success : SyncStatus.idle;
      final timeStr = '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}';
      lastSyncMessage.value = pendingCount.value == 0
          ? 'Cloud Synced at $timeStr'
          : '${pendingCount.value} operation(s) remaining in outbox (last synced at $timeStr)';

      if (!silent) {
        if (pushed == 0 && pendingCount.value > 0) {
          Get.snackbar(
            'Sync Incomplete',
            '${pendingCount.value} item(s) could not be synced to the server. They remain safely queued.',
          );
        } else if (pendingCount.value > 0) {
          Get.snackbar(
            'Partial Synchronization',
            'Pushed $pushed change(s); ${pendingCount.value} item(s) remain queued.',
          );
        } else {
          Get.snackbar(
            'Synchronization Complete',
            'Pushed $pushed local change(s) and merged $pulled cloud update(s).',
          );
        }
      }
    } catch (e) {
      _consecutiveFailures++;
      _lastFailureAt = DateTime.now();
      final isAuthExpired = e.toString().toLowerCase().contains('http 401');
      status.value = isAuthExpired ? SyncStatus.error : SyncStatus.offline;
      lastSyncMessage.value = isAuthExpired
          ? 'Session expired. Please sign in again to resume cloud sync.'
          : 'Offline: changes safely queued in local SQLite outbox';
      await refreshQueueAndConflicts();
      if (isAuthExpired) {
        if (!_shownAuthExpiredWarning && Get.overlayContext != null) {
          _shownAuthExpiredWarning = true;
          Get.snackbar(
            'Session Expired',
            'Please sign in again to resume cloud sync. Your local changes are safe.',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } else if (!silent && Get.overlayContext != null) {
        Get.snackbar(
          'Working Offline',
          'Changes are safely persisted in SQLite outbox and will sync automatically when connectivity returns.',
        );
      }
    } finally {
      isSyncing.value = false;
      if (_hasPendingSyncRequest) {
        final needsPull = _pendingRequestNeedsPull;
        final isExplicit = _pendingRequestExplicit;
        _hasPendingSyncRequest = false;
        _pendingRequestNeedsPull = false;
        _pendingRequestExplicit = false;
        Timer.run(() => syncNow(silent: !isExplicit, pushOnly: !needsPull));
      }
    }
  }
}
