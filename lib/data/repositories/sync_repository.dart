import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/database/app_database.dart';
import '../../core/database/daos/sync_dao.dart';
import '../../core/services/cloud_storage_service.dart';
import '../../core/utils/api_logger.dart';
import 'auth_repository.dart';

enum SyncStatus { idle, syncing, success, offline, error }

class SyncRepository {
  final AppDatabase db;
  final AuthRepository authRepository;
  late final SyncDao syncDao;

  String baseUrl = 'https://api.maktabflow.com';

  SyncRepository(this.db, this.authRepository) {
    syncDao = db.syncDao;
  }

  // Live count of pending unsynced changes
  Stream<int> watchPendingCount() => syncDao.watchPendingCount();

  // Get outbox items for Sync Inspector
  Future<List<SyncQueueData>> getAllQueueItems({int limit = 100}) => syncDao.getAllQueueItems(limit: limit);

  // Get unresolved conflicts
  Future<List<SyncConflictModel>> getUnresolvedConflicts() => syncDao.getUnresolvedConflicts();

  // Resolve conflict
  Future<void> resolveConflict(String conflictId, String resolution) => syncDao.resolveConflict(conflictId, resolution);

  // Reset failed items for retry
  Future<void> resetFailedItems() => syncDao.resetFailedItems();

  DateTime? _lastHealthCheckTime;
  bool _isLastOnline = false;

  /// Lightweight reachability check against Cloudflare backend health endpoint
  Future<bool> isOnline({bool force = false}) async {
    final now = DateTime.now();
    if (!force && _lastHealthCheckTime != null && now.difference(_lastHealthCheckTime!).inSeconds < 5) {
      return _isLastOnline;
    }
    try {
      final res = await http.get(Uri.parse('$baseUrl/health')).timeout(const Duration(seconds: 5));
      _isLastOnline = (res.statusCode == 200);
      _lastHealthCheckTime = now;
      return _isLastOnline;
    } catch (_) {
      _isLastOnline = false;
      _lastHealthCheckTime = now;
      return false;
    }
  }

  /// Transparent write-through callback (wired to reactive SyncController in app runtime)
  void Function()? onMutationEnqueued;

  /// Transparent Write-Through Trigger:
  /// Dispatches the mutation to the reactive SyncController debounce pipeline if wired,
  /// or directly attempts online push with safe offline fallback in tests.
  void triggerMutation() {
    if (onMutationEnqueued != null) {
      onMutationEnqueued!();
    } else {
      pushPendingIfOnline().catchError((_) => 0);
    }
  }

  /// Dual-Mode Helper:
  /// Attempts to push pending items immediately if online and authenticated.
  /// If offline or if the network is unreachable, it gracefully returns 0 without throwing,
  /// safely retaining local mutations inside the SQLite outbox.
  Future<int> pushPendingIfOnline() async {
    try {
      final token = await authRepository.getAuthToken();
      if (token == null) return 0;

      final online = await isOnline();
      if (!online) return 0;

      return await pushPending();
    } catch (_) {
      return 0;
    }
  }

  // Push local outbox mutations to Cloudflare Workers D1 backend in chunks of up to 100 items
  Future<int> pushPending({int? limit}) async {
    final token = await authRepository.getAuthToken();
    if (token == null) {
      throw Exception('Authentication token missing. Please log in.');
    }

    int totalSynced = 0;
    const int batchSize = 100;
    final Set<int> attemptedIds = <int>{};

    while (limit == null || totalSynced < limit) {
      final pendingBatch = await syncDao.getPendingItems(limit: batchSize);
      final pending = pendingBatch.where((item) => !attemptedIds.contains(item.id)).toList();
      if (pending.isEmpty) break;

      for (final item in pending) {
        attemptedIds.add(item.id);
      }

      final pendingById = {for (final item in pending) item.id: item};
      final items = <Map<String, dynamic>>[];

      for (final item in pending) {
        final payload = Map<String, dynamic>.from(jsonDecode(item.payloadJson) as Map);

        // Industry-standard offline-first media sync:
        // Upload any local file paths to Cloudflare R2 BEFORE pushing to D1 so backend
        // always stores permanent HTTPS R2 URLs and NEVER receives local device cache paths.
        if (item.targetTable == 'students') {
          final rawPhoto = payload['photo_url']?.toString();
          if (CloudStorageService.isLocalFilePath(rawPhoto)) {
            final uploadedUrl = await CloudStorageService.instance.uploadLocalFileToR2(
              category: 'students',
              entityId: item.recordId,
              localPath: rawPhoto!,
              authToken: token,
            );
            if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
              payload['photo_url'] = uploadedUrl;
              await (db.update(db.students)..where((t) => t.id.equals(item.recordId))).write(
                StudentsCompanion(photoUrl: Value(uploadedUrl)),
              );
            } else {
              // Never pollute backend D1 with local device file path
              payload.remove('photo_url');
            }
          }
        } else if (item.targetTable == 'users') {
          final rawAvatar = payload['avatar_url']?.toString();
          if (CloudStorageService.isLocalFilePath(rawAvatar)) {
            final uploadedUrl = await CloudStorageService.instance.uploadLocalFileToR2(
              category: 'staff',
              entityId: item.recordId,
              localPath: rawAvatar!,
              authToken: token,
            );
            if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
              payload['avatar_url'] = uploadedUrl;
              await (db.update(db.users)..where((t) => t.id.equals(item.recordId))).write(
                UsersCompanion(avatarUrl: Value(uploadedUrl)),
              );
              await authRepository.updateCachedUserAvatarIfMatches(item.recordId, uploadedUrl);
            } else {
              // Never pollute backend D1 with local device file path
              payload.remove('avatar_url');
            }
          }
        }

        items.add({
          'id': item.id.toString(),
          'tableName': item.targetTable,
          'recordId': item.recordId,
          'operation': item.operation,
          'payload': payload,
          'idempotencyKey': item.idempotencyKey,
          'clientRevision': item.clientRevision,
          'timestamp': item.createdAt,
        });
      }

      try {
        final response = await http
            .post(
              Uri.parse('$baseUrl/api/v1/sync/push'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({'items': items}),
            )
            .timeout(const Duration(seconds: 25));

        if (response.statusCode == 200) {
          final resData = jsonDecode(response.body);
          final processed = resData['processed'] as List<dynamic>? ?? [];

          final syncedIds = <int>[];
          for (final p in processed) {
            final qId = int.tryParse(p['id'].toString());
            if (qId != null) {
              final status = p['status'] as String? ?? '';
              if (status == 'accepted' || status == 'ignored_duplicate' || status == 'conflict_resolved') {
                syncedIds.add(qId);
                if (status == 'conflict_resolved') {
                  final orig = pendingById[qId];
                  if (orig != null) {
                    final payload = jsonDecode(orig.payloadJson) as Map<String, dynamic>;
                    await syncDao.recordConflict(
                      id: 'conf_${orig.recordId}_${DateTime.now().millisecondsSinceEpoch}',
                      recordId: orig.recordId,
                      tableName: orig.targetTable,
                      studentId: (payload['student_id'] ?? orig.recordId).toString(),
                      date: (payload['date'] ?? '').toString(),
                      localStatus: (payload['status'] ?? 'unknown').toString(),
                      serverStatus: (p['serverStatus'] ?? 'newer_revision').toString(),
                      conflictReason: 'Server had newer revision v${p['serverRevision']}',
                    );
                  }
                }
              } else {
                final errMsg = (p['error'] ?? 'Unknown sync failure').toString();
                final orig = pendingById[qId];
                final isMissingOptionalTable =
                    orig?.targetTable == 'teacher_goshwara_profiles' &&
                    errMsg.toLowerCase().contains('no such table');
                if (isMissingOptionalTable) {
                  // Backend D1 hasn't added teacher_goshwara_profiles yet; keep local SQLite copy
                  // and clear from outbox so users don't see a permanent sync error.
                  syncedIds.add(qId);
                } else {
                  await syncDao.markFailed(qId, errMsg);
                }
              }
            }
          }

          if (syncedIds.isNotEmpty) {
            await syncDao.markSynced(syncedIds);
            totalSynced += syncedIds.length;
          }
        } else {
          ApiLogger.logHttpError('POST', Uri.parse('$baseUrl/api/v1/sync/push'), response, tag: 'SYNC PUSH');
          final status = response.statusCode;
          final isTransientHttp = status == 401 || status == 408 || status == 429 || status >= 500;
          if (!isTransientHttp) {
            for (final item in pending) {
              await syncDao.markFailed(item.id, 'HTTP $status: ${response.body}');
            }
          }
          throw Exception('Server rejected sync (HTTP $status)');
        }
      } catch (e) {
        ApiLogger.logException('POST', Uri.parse('$baseUrl/api/v1/sync/push'), e, tag: 'SYNC PUSH');
        final errStr = e.toString().toLowerCase();
        final isTransient = errStr.contains('socketexception') ||
            errStr.contains('timeoutexception') ||
            errStr.contains('clientexception') ||
            errStr.contains('failed host lookup') ||
            errStr.contains('connection refused') ||
            errStr.contains('network is unreachable') ||
            errStr.contains('http 401') ||
            errStr.contains('http 408') ||
            errStr.contains('http 429') ||
            errStr.contains('http 5');

        if (!isTransient && !errStr.contains('server rejected sync')) {
          for (final item in pending) {
            await syncDao.markFailed(item.id, e.toString());
          }
        }
        // If earlier batches succeeded, return partial count instead of losing it.
        if (totalSynced > 0) {
          return totalSynced;
        }
        rethrow;
      }
    }

    return totalSynced;
  }

  // Pull incremental or full updates from Cloudflare Workers and merge into local SQLite
  Future<int> pullLatest(String schoolId, {bool forceFull = false}) async {
    final token = await authRepository.getAuthToken();
    if (token == null) return 0;

    final prefs = await SharedPreferences.getInstance();
    final cursorKey = 'sync_pull_cursor_$schoolId';
    final rawCursor = forceFull ? 0 : (prefs.getInt(cursorKey) ?? 0);
    // 5-second overlap window prevents missing concurrent writes or minor clock skew
    // (safe & idempotent because merges use insertOnConflictUpdate / revision checks).
    final sinceTimestamp = rawCursor > 5000 ? rawCursor - 5000 : 0;

    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/v1/sync/pull?school_id=$schoolId&since_timestamp=$sinceTimestamp'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final serverTimestamp = body['serverTimestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
        if (body['unchanged'] == true) {
          await prefs.setInt(cursorKey, serverTimestamp);
          return 0;
        }
        final data = body['data'] as Map<String, dynamic>? ?? {};
        if (data.isEmpty) {
          await prefs.setInt(cursorKey, serverTimestamp);
          return 0;
        }

        int mergedCount = 0;

        await db.transaction(() async {
          // 1. Merge Schools
          final schoolsList = data['schools'] as List<dynamic>? ?? [];
          for (final raw in schoolsList) {
            final sc = raw as Map<String, dynamic>;
            await db.into(db.schools).insertOnConflictUpdate(
                  SchoolsCompanion.insert(
                    id: sc['id'].toString(),
                    name: sc['name'].toString(),
                    code: sc['code'].toString(),
                    address: Value(sc['address']?.toString()),
                    phone: Value(sc['phone']?.toString()),
                    logoUrl: Value(sc['logo_url']?.toString()),
                    academicYearStart: (sc['academic_year_start'] ?? '2026-04-01').toString(),
                    academicYearEnd: (sc['academic_year_end'] ?? '2027-03-31').toString(),
                    createdAt: int.tryParse(sc['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(sc['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(int.tryParse(sc['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 2. Merge School Settings
          final settingsList = data['school_settings'] as List<dynamic>? ?? [];
          for (final raw in settingsList) {
            final st = raw as Map<String, dynamic>;
            await db.into(db.schoolSettings).insertOnConflictUpdate(
                  SchoolSettingsCompanion.insert(
                    schoolId: st['school_id'].toString(),
                    schoolType: Value((st['school_type'] ?? 'GPS').toString()),
                    district: Value((st['district'] ?? 'Peshawar').toString()),
                    tehsil: Value((st['tehsil'] ?? 'City Peshawar').toString()),
                    circleOffice: Value((st['circle_office'] ?? 'ASDEO Circle City-I').toString()),
                    unionCouncil: Value((st['union_council'] ?? 'UC-12').toString()),
                    climateZone: Value((st['climate_zone'] ?? 'summer_zone').toString()),
                    openingTime: Value((st['opening_time'] ?? '08:00').toString()),
                    closingTime: Value((st['closing_time'] ?? '13:30').toString()),
                    lateCutoffTime: Value((st['late_cutoff_time'] ?? '08:15').toString()),
                    headTeacherName: Value((st['head_teacher_name'] ?? 'Head Teacher').toString()),
                    deoName: Value((st['deo_name'] ?? 'DEO Peshawar').toString()),
                    circleSdeoName: Value((st['circle_sdeo_name'] ?? '').toString()),
                    centerInchargeName: Value((st['center_incharge_name'] ?? '').toString()),
                    goshwaraNo: Value((st['goshwara_no'] ?? '').toString()),
                    naConstituency: Value((st['na_constituency'] ?? '').toString()),
                    pkConstituency: Value((st['pk_constituency'] ?? '').toString()),
                    ltrcCenter: Value((st['ltrc_center'] ?? '').toString()),
                    sanctionedPostsPsht: Value(int.tryParse(st['sanctioned_posts_psht']?.toString() ?? '1') ?? 1),
                    sanctionedPostsSpst: Value(int.tryParse(st['sanctioned_posts_spst']?.toString() ?? '4') ?? 4),
                    sanctionedPostsPst: Value(int.tryParse(st['sanctioned_posts_pst']?.toString() ?? '4') ?? 4),
                    vacantPostsPst: Value(int.tryParse(st['vacant_posts_pst']?.toString() ?? '0') ?? 0),
                    vacantPostsChowkidar: Value(int.tryParse(st['vacant_posts_chowkidar']?.toString() ?? '0') ?? 0),
                    classroomsInstructional: Value(int.tryParse(st['classrooms_instructional']?.toString() ?? '3') ?? 3),
                    classroomsNonInstructional: Value(int.tryParse(st['classrooms_non_instructional']?.toString() ?? '0') ?? 0),
                    establishmentYear: Value((st['establishment_year'] ?? '').toString()),
                    constructionYear: Value((st['construction_year'] ?? '').toString()),
                    facilityElectricity: Value((st['facility_electricity'] != null ? (st['facility_electricity'] == 1 || st['facility_electricity'] == true) : true) ? 1 : 0),
                    facilityWaterPipe: Value((st['facility_water_pipe'] != null ? (st['facility_water_pipe'] == 1 || st['facility_water_pipe'] == true) : true) ? 1 : 0),
                    facilityWaterWell: Value((st['facility_water_well'] != null ? (st['facility_water_well'] == 1 || st['facility_water_well'] == true) : false) ? 1 : 0),
                    facilitySolar: Value((st['facility_solar'] != null ? (st['facility_solar'] == 1 || st['facility_solar'] == true) : true) ? 1 : 0),
                    facilityBoundaryWall: Value((st['facility_boundary_wall'] != null ? (st['facility_boundary_wall'] == 1 || st['facility_boundary_wall'] == true) : true) ? 1 : 0),
                    facilityPlayArea: Value((st['facility_play_area'] != null ? (st['facility_play_area'] == 1 || st['facility_play_area'] == true) : false) ? 1 : 0),
                    facilityOffice: Value((st['facility_office'] != null ? (st['facility_office'] == 1 || st['facility_office'] == true) : true) ? 1 : 0),
                    facilityToiletCount: Value(int.tryParse(st['facility_toilet_count']?.toString() ?? '2') ?? 2),
                    ptcChairmanName: Value((st['ptc_chairman_name'] ?? '').toString()),
                    ptcBankName: Value((st['ptc_bank_name'] ?? '').toString()),
                    ptcAccountNo: Value((st['ptc_account_no'] ?? '').toString()),
                    ptcSanctionDate: Value((st['ptc_sanction_date'] ?? '').toString()),
                    fundTotalBudget: Value(double.tryParse(st['fund_total_budget']?.toString() ?? '0') ?? 0.0),
                    fundTotalSpent: Value(double.tryParse(st['fund_total_spent']?.toString() ?? '0') ?? 0.0),
                    workingDaysCsv: Value((st['working_days_csv'] ?? '1,2,3,4,5,6').toString()),
                    updatedAt: Value(int.tryParse(st['updated_at']?.toString() ?? '0') ?? 0),
                    revision: Value(int.tryParse(st['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 3. Merge Classes
          final classesList = data['classes'] as List<dynamic>? ?? [];
          for (final raw in classesList) {
            final c = raw as Map<String, dynamic>;
            await db.into(db.classes).insertOnConflictUpdate(
                  ClassesCompanion.insert(
                    id: c['id'].toString(),
                    schoolId: c['school_id'].toString(),
                    name: c['name'].toString(),
                    numericLevel: Value(int.tryParse(c['numeric_level']?.toString() ?? '1') ?? 1),
                    createdAt: int.tryParse(c['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(c['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(int.tryParse(c['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 4. Merge Sections
          final sectionsList = data['sections'] as List<dynamic>? ?? [];
          for (final raw in sectionsList) {
            final s = raw as Map<String, dynamic>;
            await db.into(db.sections).insertOnConflictUpdate(
                  SectionsCompanion.insert(
                    id: s['id'].toString(),
                    schoolId: s['school_id'].toString(),
                    classId: s['class_id'].toString(),
                    name: s['name'].toString(),
                    teacherId: Value(s['teacher_id']?.toString()),
                    createdAt: int.tryParse(s['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(s['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(int.tryParse(s['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 5. Merge Students (including tombstones is_deleted == 1)
          final studentsList = data['students'] as List<dynamic>? ?? [];
          for (final raw in studentsList) {
            final st = raw as Map<String, dynamic>;
            final stId = st['id'].toString();
            final isDeleted = (st['is_deleted'] == 1 || st['is_deleted'] == true);
            final remotePhoto = st['photo_url']?.toString();
            String? resolvedPhoto =
                (remotePhoto != null && !CloudStorageService.isLocalFilePath(remotePhoto))
                    ? remotePhoto
                    : null;
            if (resolvedPhoto == null) {
              final localSt = await (db.select(db.students)..where((t) => t.id.equals(stId))).getSingleOrNull();
              resolvedPhoto = localSt?.photoUrl;
            }
            await db.into(db.students).insertOnConflictUpdate(
                  StudentsCompanion.insert(
                    id: stId,
                    schoolId: st['school_id'].toString(),
                    classId: st['class_id'].toString(),
                    sectionId: st['section_id'].toString(),
                    admissionNumber: st['admission_number'].toString(),
                    rollNumber: Value(st['roll_number']?.toString()),
                    fullName: st['full_name'].toString(),
                    fatherOrGuardianName: st['father_or_guardian_name'].toString(),
                    gender: (st['gender'] ?? 'male').toString(),
                    dateOfBirth: Value(st['date_of_birth']?.toString()),
                    admissionDate: (st['admission_date'] ?? '2026-04-01').toString(),
                    status: Value((st['status'] ?? 'active').toString()),
                    qrToken: st['qr_token'].toString(),
                    photoUrl: Value(resolvedPhoto),
                    isDeleted: Value(isDeleted),
                    createdAt: int.tryParse(st['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(st['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(int.tryParse(st['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 6. Merge Parent Contacts
          final parentContactsList = data['parent_contacts'] as List<dynamic>? ?? [];
          for (final raw in parentContactsList) {
            final p = raw as Map<String, dynamic>;
            final serverRev = int.tryParse(p['revision']?.toString() ?? '1') ?? 1;
            await db.into(db.parentContacts).insertOnConflictUpdate(
                  ParentContactsCompanion.insert(
                    id: p['id'].toString(),
                    studentId: p['student_id'].toString(),
                    relation: (p['relation'] ?? 'father').toString(),
                    phoneNumber: p['phone_number'].toString(),
                    whatsappEnabled: Value(p['whatsapp_enabled'] == 1 || p['whatsapp_enabled'] == true),
                    notifyAbsent: Value(p['notify_absent'] == 1 || p['notify_absent'] == true),
                    notifyLate: Value(p['notify_late'] == 1 || p['notify_late'] == true),
                    notifyLeave: Value(p['notify_leave'] == 1 || p['notify_leave'] == true),
                    createdAt: int.tryParse(p['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(p['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(serverRev),
                  ),
                );
            mergedCount++;
          }

          // 7. Merge Student Extended Info
          final extList = data['student_extended_info'] as List<dynamic>? ?? [];
          for (final raw in extList) {
            final e = raw as Map<String, dynamic>;
            final studentId = e['student_id'].toString();
            final prevTokens = e['previous_qr_tokens_json'] is String
                ? e['previous_qr_tokens_json'].toString()
                : jsonEncode(e['previous_qr_tokens_json'] ?? []);
            await db.into(db.studentExtendedInfo).insertOnConflictUpdate(
                  StudentExtendedInfoCompanion.insert(
                    studentId: studentId,
                    studentBForm: Value(e['student_b_form']?.toString()),
                    fatherCnic: Value(e['father_cnic']?.toString()),
                    motherName: Value(e['mother_name']?.toString()),
                    domicileDistrict: Value(e['domicile_district']?.toString() ?? 'Peshawar'),
                    leavingDate: Value(e['leaving_date']?.toString()),
                    leavingReason: Value(e['leaving_reason']?.toString()),
                    slcNumber: Value(e['slc_number']?.toString()),
                    freeBooksIssued: Value((e['free_books_issued'] == 1 || e['free_books_issued'] == true) ? 1 : 0),
                    isVaccinated: Value((e['is_vaccinated'] == 1 || e['is_vaccinated'] == true) ? 1 : 0),
                    vaccineFirstDoseDate: Value(e['vaccine_first_dose_date']?.toString()),
                    vaccineSecondDoseDate: Value(e['vaccine_second_dose_date']?.toString()),
                    previousQrTokensJson: Value(prevTokens),
                    updatedAt: Value(int.tryParse(e['updated_at']?.toString() ?? '0') ?? 0),
                    revision: Value(int.tryParse(e['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // 8. Merge Holidays
          final holidaysList = data['holidays'] as List<dynamic>? ?? [];
          for (final raw in holidaysList) {
            final h = raw as Map<String, dynamic>;
            await db.into(db.schoolCalendarHolidays).insertOnConflictUpdate(
                  SchoolCalendarHolidaysCompanion.insert(
                    id: h['id'].toString(),
                    schoolId: h['school_id'].toString(),
                    date: h['date'].toString(),
                    description: h['description'].toString(),
                    isInstructionalDay: Value(h['is_instructional_day'] == 1 || h['is_instructional_day'] == true),
                    createdAt: int.tryParse(h['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(h['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(int.tryParse(h['revision']?.toString() ?? '1') ?? 1),
                  ),
                );
            mergedCount++;
          }

          // Check pending local outbox items so we never overwrite an unpushed offline mutation
          final pendingOutbox = await syncDao.getPendingItems(limit: 500);
          final pendingStudentDates = <String>{};
          final pendingSessionKeys = <String>{};
          for (final item in pendingOutbox) {
            try {
              final p = jsonDecode(item.payloadJson) as Map<String, dynamic>;
              if (item.targetTable == 'attendance_records') {
                pendingStudentDates.add('${p['student_id']}|${p['date']}');
              } else if (item.targetTable == 'attendance_sessions') {
                pendingSessionKeys.add('${p['section_id']}|${p['date']}');
              }
            } catch (_) {}
          }

          // 9. Merge Attendance Records (conflict-free on UNIQUE(student_id, date))
          final attendanceList = data['attendance'] as List<dynamic>? ?? [];
          for (final raw in attendanceList) {
            final a = raw as Map<String, dynamic>;
            final studentId = a['student_id'].toString();
            final date = a['date'].toString();
            if (pendingStudentDates.contains('$studentId|$date')) {
              continue;
            }
            final serverRev = int.tryParse(a['revision']?.toString() ?? '1') ?? 1;

            await db.customStatement('''
              INSERT INTO attendance_records
                (id, school_id, student_id, class_id, section_id, date, status, arrival_time, departure_time, remarks, marked_by_user_id, marking_method, idempotency_key, created_at, updated_at, revision)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
              ON CONFLICT(student_id, date) DO UPDATE SET
                status = excluded.status,
                arrival_time = excluded.arrival_time,
                departure_time = excluded.departure_time,
                remarks = excluded.remarks,
                marked_by_user_id = excluded.marked_by_user_id,
                marking_method = excluded.marking_method,
                updated_at = excluded.updated_at,
                revision = excluded.revision
              WHERE excluded.revision >= attendance_records.revision
            ''', [
              a['id'].toString(),
              a['school_id'].toString(),
              studentId,
              a['class_id'].toString(),
              a['section_id'].toString(),
              date,
              a['status'].toString(),
              a['arrival_time']?.toString(),
              a['departure_time']?.toString(),
              a['remarks']?.toString(),
              a['marked_by_user_id'].toString(),
              (a['marking_method'] ?? 'manual').toString(),
              a['idempotency_key'].toString(),
              int.tryParse(a['created_at']?.toString() ?? '0') ?? 0,
              int.tryParse(a['updated_at']?.toString() ?? '0') ?? 0,
              serverRev,
            ]);
            mergedCount++;
          }

          // 10. Merge Users / Staff Members
          final usersList = data['users'] as List<dynamic>? ?? [];
          for (final raw in usersList) {
            final u = raw as Map<String, dynamic>;
            final uId = u['id'].toString();
            final serverRev = int.tryParse(u['revision']?.toString() ?? '1') ?? 1;
            final remoteAvatar = u['avatar_url']?.toString();
            String? resolvedAvatar =
                (remoteAvatar != null && !CloudStorageService.isLocalFilePath(remoteAvatar))
                    ? remoteAvatar
                    : null;
            if (resolvedAvatar == null) {
              final localUser = await (db.select(db.users)..where((t) => t.id.equals(uId))).getSingleOrNull();
              resolvedAvatar = localUser?.avatarUrl;
            }

            await db.into(db.users).insertOnConflictUpdate(
                  UsersCompanion.insert(
                    id: uId,
                    schoolId: u['school_id'].toString(),
                    name: u['name'].toString(),
                    email: Value(u['email']?.toString()),
                    phone: Value(u['phone']?.toString()),
                    role: (u['role'] ?? 'teacher').toString(),
                    pinCodeHash: Value(u['pin_code_hash']?.toString()),
                    avatarUrl: Value(resolvedAvatar),
                    cnic: Value(u['cnic']?.toString()),
                    designation: Value(u['designation']?.toString() ?? 'Primary School Teacher (PST)'),
                    isActive: Value(u['is_active'] == 1 || u['is_active'] == true),
                    createdAt: int.tryParse(u['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(u['updated_at']?.toString() ?? '0') ?? 0,
                    revision: Value(serverRev),
                  ),
                );
            mergedCount++;
          }

          // 11. Merge Attendance Sessions (conflict-free on UNIQUE(section_id, date))
          final sessionsList = data['sessions'] as List<dynamic>? ?? [];
          for (final raw in sessionsList) {
            final s = raw as Map<String, dynamic>;
            final sectionId = s['section_id'].toString();
            final date = s['date'].toString();
            if (pendingSessionKeys.contains('$sectionId|$date')) {
              continue;
            }
            final serverRev = int.tryParse(s['revision']?.toString() ?? '1') ?? 1;

            await db.into(db.attendanceSessions).insertOnConflictUpdate(
                  AttendanceSessionsCompanion.insert(
                    id: s['id'].toString(),
                    schoolId: s['school_id'].toString(),
                    classId: s['class_id'].toString(),
                    sectionId: sectionId,
                    date: date,
                    status: Value((s['status'] ?? 'draft').toString()),
                    finalizedByUserId: Value(s['finalized_by_user_id']?.toString()),
                    finalizedAt: Value(s['finalized_at'] != null ? int.tryParse(s['finalized_at'].toString()) : null),
                    notes: Value(s['notes']?.toString()),
                    updatedAt: int.tryParse(s['updated_at']?.toString() ?? '0') ?? DateTime.now().millisecondsSinceEpoch,
                    revision: Value(serverRev),
                  ),
                );
            mergedCount++;
          }

          // 12. Merge Correction Requests
          final correctionsList = data['corrections'] as List<dynamic>? ?? [];
          for (final raw in correctionsList) {
            final cr = raw as Map<String, dynamic>;
            await db.into(db.correctionRequests).insertOnConflictUpdate(
                  CorrectionRequestsCompanion.insert(
                    id: cr['id'].toString(),
                    schoolId: cr['school_id'].toString(),
                    attendanceRecordId: cr['attendance_record_id'].toString(),
                    studentId: cr['student_id'].toString(),
                    studentName: Value(cr['student_name']?.toString()),
                    classId: cr['class_id'].toString(),
                    sectionId: cr['section_id'].toString(),
                    date: cr['date'].toString(),
                    oldStatus: cr['old_status'].toString(),
                    proposedStatus: cr['proposed_status'].toString(),
                    reason: cr['reason'].toString(),
                    requestedByUserId: cr['requested_by_user_id'].toString(),
                    requestedByName: Value(cr['requested_by_name']?.toString()),
                    status: Value((cr['status'] ?? 'pending').toString()),
                    reviewedByUserId: Value(cr['reviewed_by_user_id']?.toString()),
                    reviewRemarks: Value(cr['review_remarks']?.toString()),
                    createdAt: int.tryParse(cr['created_at']?.toString() ?? '0') ?? 0,
                    updatedAt: int.tryParse(cr['updated_at']?.toString() ?? '0') ?? 0,
                  ),
                );
            mergedCount++;
          }

          // 13. Merge Teacher Goshwara Profiles
          final goshwaraList = data['teacher_goshwara_profiles'] as List<dynamic>? ?? [];
          for (final raw in goshwaraList) {
            final g = raw as Map<String, dynamic>;
            await db.customStatement('''
              INSERT INTO teacher_goshwara_profiles
                (user_id, father_name, personal_no, dob, academic_qualification, professional_qualification, appointment_date, transfer_in_date, current_bps, bps_award_date, basic_pay, village, union_council, district, employment_type, is_teaching, updated_at, revision)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
              ON CONFLICT(user_id) DO UPDATE SET
                father_name = excluded.father_name,
                personal_no = excluded.personal_no,
                dob = excluded.dob,
                academic_qualification = excluded.academic_qualification,
                professional_qualification = excluded.professional_qualification,
                appointment_date = excluded.appointment_date,
                transfer_in_date = excluded.transfer_in_date,
                current_bps = excluded.current_bps,
                bps_award_date = excluded.bps_award_date,
                basic_pay = excluded.basic_pay,
                village = excluded.village,
                union_council = excluded.union_council,
                district = excluded.district,
                employment_type = excluded.employment_type,
                is_teaching = excluded.is_teaching,
                updated_at = excluded.updated_at,
                revision = excluded.revision
              WHERE excluded.revision >= teacher_goshwara_profiles.revision
            ''', [
              g['user_id'].toString(),
              (g['father_name'] ?? '').toString(),
              (g['personal_no'] ?? '').toString(),
              (g['dob'] ?? '').toString(),
              (g['academic_qualification'] ?? '').toString(),
              (g['professional_qualification'] ?? '').toString(),
              (g['appointment_date'] ?? '').toString(),
              (g['transfer_in_date'] ?? '').toString(),
              (g['current_bps'] ?? '').toString(),
              (g['bps_award_date'] ?? '').toString(),
              double.tryParse(g['basic_pay']?.toString() ?? '0') ?? 0.0,
              (g['village'] ?? '').toString(),
              (g['union_council'] ?? '').toString(),
              (g['district'] ?? '').toString(),
              (g['employment_type'] ?? 'permanent').toString(),
              (g['is_teaching'] == 0 || g['is_teaching'] == false) ? 0 : 1,
              int.tryParse(g['updated_at']?.toString() ?? '0') ?? 0,
              int.tryParse(g['revision']?.toString() ?? '1') ?? 1,
            ]);
            mergedCount++;
          }
        });

        await prefs.setInt(cursorKey, serverTimestamp);
        return mergedCount;
      }
      return 0;
    } catch (e) {
      // For network errors (common in rural Pakistan), silently return 0.
      // For auth/server errors, rethrow so the controller can handle them.
      final errStr = e.toString().toLowerCase();
      final isNetworkError = errStr.contains('socketexception') ||
          errStr.contains('timeoutexception') ||
          errStr.contains('clientexception') ||
          errStr.contains('failed host lookup') ||
          errStr.contains('connection refused') ||
          errStr.contains('network is unreachable');
      if (isNetworkError) return 0;
      rethrow;
    }
  }

  /// Scans local SQLite students and users for any photos/avatars still stored as local file
  /// paths (e.g. captured while offline), uploads them to Cloudflare R2, and replaces the local
  /// paths with permanent HTTPS R2 URLs in both local SQLite and Cloudflare D1.
  Future<int> syncPendingLocalMedia(String schoolId) async {
    final token = await authRepository.getAuthToken();
    if (token == null || token.startsWith('offline_token_')) return 0;

    int uploadedCount = 0;

    // 1. Students with local photo paths
    final localStudents = await (db.select(db.students)
          ..where((t) => t.schoolId.equals(schoolId) & t.isDeleted.equals(false)))
        .get();
    for (final st in localStudents) {
      if (CloudStorageService.isLocalFilePath(st.photoUrl)) {
        final r2Url = await CloudStorageService.instance.uploadLocalFileToR2(
          category: 'students',
          entityId: st.id,
          localPath: st.photoUrl!,
          authToken: token,
        );
        if (r2Url != null && r2Url.isNotEmpty) {
          await (db.update(db.students)..where((t) => t.id.equals(st.id))).write(
            StudentsCompanion(
              photoUrl: Value(r2Url),
              updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
          uploadedCount++;
        }
      }
    }

    // 2. Users/Teachers with local avatar paths
    final localUsers = await (db.select(db.users)
          ..where((t) => t.schoolId.equals(schoolId)))
        .get();
    for (final u in localUsers) {
      if (CloudStorageService.isLocalFilePath(u.avatarUrl)) {
        final r2Url = await CloudStorageService.instance.uploadLocalFileToR2(
          category: 'staff',
          entityId: u.id,
          localPath: u.avatarUrl!,
          authToken: token,
        );
        if (r2Url != null && r2Url.isNotEmpty) {
          await (db.update(db.users)..where((t) => t.id.equals(u.id))).write(
            UsersCompanion(
              avatarUrl: Value(r2Url),
              updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
          await authRepository.updateCachedUserAvatarIfMatches(u.id, r2Url);
          uploadedCount++;
        }
      }
    }

    return uploadedCount;
  }

  // Purge already synced items
  Future<int> purgeCompleted() => syncDao.purgeSynced();
}
