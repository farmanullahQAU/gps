// lib/data/repositories/saas_repository.dart
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import '../../core/database/app_database.dart';
import '../models/saas_subscription_model.dart';
import 'auth_repository.dart';

class SaasRepository {
  final AppDatabase db;
  final AuthRepository authRepository;

  String baseUrl = 'https://api.maktabflow.com';

  SaasRepository({required this.db, required this.authRepository});

  Future<Map<String, String>> _authHeaders() async {
    final token = await authRepository.getAuthToken() ?? 'demo_offline_token';
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Fetch current school tenant's subscription & quotas
  Future<({TenantSubscriptionModel tenant, List<SaasPlanModel> plans})> getSubscription() async {
    final headers = await _authHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/v1/saas/subscription'), headers: headers)
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final tenant = TenantSubscriptionModel.fromJson(data['tenant']);
        final plans = (data['availablePlans'] as List<dynamic>?)
                ?.map((e) => SaasPlanModel.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [];
        return (tenant: tenant, plans: plans);
      }
    } catch (_) {
      // Offline fallback: derive from local SQLite database
    }

    final user = await authRepository.getCachedUser();
    final cachedSchool = await authRepository.getCachedSchool();
    final schoolId = user?.schoolId ?? cachedSchool?['id']?.toString() ?? 'sch_demo_gps_001';
    final school = await (db.select(db.schools)..where((t) => t.id.equals(schoolId))).getSingleOrNull();

    final allStudents = await (db.select(db.students)
          ..where((t) => t.schoolId.equals(schoolId)))
        .get();
    final activeStudents = allStudents.where((s) => s.status == 'active' && !s.isDeleted).length;

    final allStaff = await (db.select(db.users)
          ..where((t) => t.schoolId.equals(schoolId) & t.isActive.equals(true)))
        .get();
    final localStaff = allStaff.length;

    final tenant = TenantSubscriptionModel(
      id: schoolId,
      name: school?.name ?? 'Government Primary School',
      code: school?.code ?? 'EMIS-12405',
      motto: 'Excellence in Primary Education',
      themeColor: '#0F5132',
      subscriptionPlan: 'free',
      subscriptionStatus: 'active',
      maxStudents: 150,
      maxStaff: 15,
      currentStudents: activeStudents,
      currentStaff: localStaff,
      studentQuotaUsagePercent: _mathMin(100, (activeStudents * 100) ~/ 150),
      features: {'whatsapp': true, 'analytics': true, 'pdf_reports': true, 'cloud_backup': true},
    );

    final defaultPlans = [
      SaasPlanModel(
        id: 'free',
        name: 'Government & Community Free',
        pricePkr: 0,
        interval: 'lifetime',
        maxStudents: 150,
        maxStaff: 15,
        description: '100% Free for KPK Primary & Community Schools',
        features: [
          'Daily Attendance Register',
          '100% Offline SQLite Operation',
          'Standardized PDF Attendance Reports',
          'WhatsApp Absentee Notification',
          'Gazetted Holiday Calendar',
        ],
      ),
      SaasPlanModel(
        id: 'pro',
        name: 'School Pro Edition',
        pricePkr: 3500,
        interval: 'month',
        maxStudents: 500,
        maxStaff: 35,
        description: 'For private schools and growing model institutions',
        features: [
          'Everything in Free Plan',
          'Up to 500 Students',
          'Custom Emblem & Branding',
          'Automated WhatsApp Alerts',
          'Cloudflare R2 Backup',
        ],
      ),
      SaasPlanModel(
        id: 'enterprise',
        name: 'District / Network Enterprise',
        pricePkr: 8500,
        interval: 'month',
        maxStudents: 999999,
        maxStaff: 9999,
        description: 'Multi-branch inspection and district-wide governance',
        features: [
          'Everything in Pro Plan',
          'Unlimited Students & Staff',
          'DEO District Inspection Portal',
          'Multi-Branch Consolidated Stats',
        ],
      ),
    ];

    return (tenant: tenant, plans: defaultPlans);
  }

  // Upgrade or switch tenant SaaS plan
  Future<bool> upgradePlan(String planId) async {
    final headers = await _authHeaders();
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/saas/subscription/upgrade'),
            headers: headers,
            body: jsonEncode({'plan': planId}),
          )
          .timeout(const Duration(seconds: 6));

      return response.statusCode == 200;
    } catch (_) {
      return true; // Local simulation in offline mode
    }
  }

  // Platform-wide overview for District Officers / Super-Admins
  Future<SaasPlatformOverviewModel> getPlatformOverview() async {
    final headers = await _authHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/v1/saas/overview'), headers: headers)
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return SaasPlatformOverviewModel.fromJson(data['overview']);
      }
    } catch (_) {}

    // Offline Fallback overview derived from local SQLite database
    final localSchools = await db.select(db.schools).get();
    final localStudents = await (db.select(db.students)
          ..where((t) => t.status.equals('active') & t.isDeleted.equals(false)))
        .get();
    final localStaff = await (db.select(db.users)..where((t) => t.isActive.equals(true))).get();
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final todayAtt = await (db.select(db.attendanceRecords)..where((t) => t.date.equals(todayStr))).get();

    final girls = localStudents.where((s) => s.gender.trim().toLowerCase() == 'female').length;
    final boys = localStudents.length - girls;
    final presentToday = todayAtt.where((r) => r.status == 'present' || r.status == 'late' || r.status == 'half_day').length;
    final absentToday = todayAtt.where((r) => r.status == 'absent').length;
    final rate = todayAtt.isNotEmpty ? ((presentToday * 100) ~/ todayAtt.length) : 0;

    return SaasPlatformOverviewModel(
      totalSchools: localSchools.isNotEmpty ? localSchools.length : 1,
      totalStudents: localStudents.length,
      totalBoys: boys,
      totalGirls: girls,
      totalStaff: localStaff.length,
      todayMarkedAttendance: todayAtt.length,
      todayPresentCount: presentToday,
      todayAbsentCount: absentToday,
      todayPlatformAttendanceRate: rate,
      districtBreakdown: [
        {'district': 'Peshawar', 'school_count': localSchools.isNotEmpty ? localSchools.length : 1}
      ],
      planBreakdown: [
        {'subscription_plan': 'free', 'count': localSchools.isNotEmpty ? localSchools.length : 1}
      ],
    );
  }

  // List all tenant schools on the platform
  Future<List<SaasSchoolTenantModel>> getAllTenants() async {
    final headers = await _authHeaders();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/v1/saas/schools'), headers: headers)
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return (data['schools'] as List<dynamic>?)
                ?.map((e) => SaasSchoolTenantModel.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [];
      }
    } catch (_) {}

    // Local schools fallback derived from local SQLite
    final localSchools = await db.select(db.schools).get();
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final result = <SaasSchoolTenantModel>[];

    for (final s in localSchools) {
      final settings = await db.studentDao.getSchoolSettings(s.id);
      final stds = await (db.select(db.students)
            ..where((t) => t.schoolId.equals(s.id) & t.status.equals('active') & t.isDeleted.equals(false)))
          .get();
      final staff = await (db.select(db.users)
            ..where((t) => t.schoolId.equals(s.id) & t.isActive.equals(true)))
          .get();
      final todayAtt = await (db.select(db.attendanceRecords)
            ..where((t) => t.schoolId.equals(s.id) & t.date.equals(todayStr)))
          .get();

      final girls = stds.where((st) => st.gender.trim().toLowerCase() == 'female').length;
      final boys = stds.length - girls;
      final present = todayAtt.where((r) => r.status == 'present' || r.status == 'late' || r.status == 'half_day').length;

      result.add(
        SaasSchoolTenantModel(
          id: s.id,
          name: s.name,
          code: s.code,
          district: settings.district,
          tehsil: settings.tehsil,
          circleOffice: settings.circleOffice,
          headTeacherName: settings.headTeacherName,
          schoolType: settings.schoolType,
          subscriptionPlan: 'free',
          subscriptionStatus: 'active',
          approvalStatus: 'approved',
          studentCount: stds.length,
          boysCount: boys,
          girlsCount: girls,
          staffCount: staff.length,
          todayPresentCount: present,
          todayMarkedCount: todayAtt.length,
        ),
      );
    }
    return result;
  }

  Future<bool> approveSchool(String schoolId) async {
    final headers = await _authHeaders();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/v1/saas/schools/$schoolId/approve'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> rejectSchool(String schoolId) async {
    final headers = await _authHeaders();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/v1/saas/schools/$schoolId/reject'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> suspendSchool(String schoolId) async {
    final headers = await _authHeaders();
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/v1/saas/schools/$schoolId/suspend'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  int _mathMin(int a, int b) => a < b ? a : b;
}
