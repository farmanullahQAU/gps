// lib/data/models/saas_subscription_model.dart

class TenantSubscriptionModel {
  final String id;
  final String name;
  final String code;
  final String motto;
  final String themeColor;
  final String subscriptionPlan; // 'free' | 'pro' | 'enterprise'
  final String subscriptionStatus; // 'active' | 'trial' | 'past_due'
  final int maxStudents;
  final int maxStaff;
  final int currentStudents;
  final int currentStaff;
  final int studentQuotaUsagePercent;
  final Map<String, dynamic> features;

  TenantSubscriptionModel({
    required this.id,
    required this.name,
    required this.code,
    required this.motto,
    required this.themeColor,
    required this.subscriptionPlan,
    required this.subscriptionStatus,
    required this.maxStudents,
    required this.maxStaff,
    required this.currentStudents,
    required this.currentStaff,
    required this.studentQuotaUsagePercent,
    required this.features,
  });

  bool get isPro => subscriptionPlan == 'pro';
  bool get isEnterprise => subscriptionPlan == 'enterprise';
  bool get isFree => subscriptionPlan == 'free';

  factory TenantSubscriptionModel.fromJson(Map<String, dynamic> json) => TenantSubscriptionModel(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'School',
        code: json['code'] as String? ?? 'EMIS',
        motto: json['motto'] as String? ?? 'Excellence in Primary Education',
        themeColor: json['themeColor'] as String? ?? '#0F5132',
        subscriptionPlan: json['subscriptionPlan'] as String? ?? 'free',
        subscriptionStatus: json['subscriptionStatus'] as String? ?? 'active',
        maxStudents: json['maxStudents'] as int? ?? 150,
        maxStaff: json['maxStaff'] as int? ?? 15,
        currentStudents: json['currentStudents'] as int? ?? 0,
        currentStaff: json['currentStaff'] as int? ?? 0,
        studentQuotaUsagePercent: json['studentQuotaUsagePercent'] as int? ?? 0,
        features: json['features'] as Map<String, dynamic>? ?? {},
      );
}

class SaasPlanModel {
  final String id;
  final String name;
  final int pricePkr;
  final String interval;
  final int maxStudents;
  final int maxStaff;
  final String description;
  final List<String> features;

  SaasPlanModel({
    required this.id,
    required this.name,
    required this.pricePkr,
    required this.interval,
    required this.maxStudents,
    required this.maxStaff,
    required this.description,
    required this.features,
  });

  factory SaasPlanModel.fromJson(Map<String, dynamic> json) => SaasPlanModel(
        id: json['id'] as String? ?? 'free',
        name: json['name'] as String? ?? 'Free',
        pricePkr: json['pricePkr'] as int? ?? 0,
        interval: json['interval'] as String? ?? 'lifetime',
        maxStudents: json['maxStudents'] as int? ?? 150,
        maxStaff: json['maxStaff'] as int? ?? 15,
        description: json['description'] as String? ?? '',
        features: (json['features'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      );
}

class SaasPlatformOverviewModel {
  final int totalSchools;
  final int totalStudents;
  final int totalBoys;
  final int totalGirls;
  final int totalStaff;
  final int todayMarkedAttendance;
  final int todayPresentCount;
  final int todayAbsentCount;
  final int todayPlatformAttendanceRate;
  final List<Map<String, dynamic>> districtBreakdown;
  final List<Map<String, dynamic>> planBreakdown;

  SaasPlatformOverviewModel({
    required this.totalSchools,
    required this.totalStudents,
    this.totalBoys = 0,
    this.totalGirls = 0,
    required this.totalStaff,
    required this.todayMarkedAttendance,
    this.todayPresentCount = 0,
    this.todayAbsentCount = 0,
    required this.todayPlatformAttendanceRate,
    required this.districtBreakdown,
    required this.planBreakdown,
  });

  factory SaasPlatformOverviewModel.fromJson(Map<String, dynamic> json) {
    final totalStd = json['totalStudents'] as int? ?? 0;
    final girls = json['totalGirls'] as int? ?? 0;
    final boys = json['totalBoys'] as int? ?? (totalStd - girls).clamp(0, totalStd);
    return SaasPlatformOverviewModel(
      totalSchools: json['totalSchools'] as int? ?? 0,
      totalStudents: totalStd,
      totalBoys: boys,
      totalGirls: girls,
      totalStaff: json['totalStaff'] as int? ?? 0,
      todayMarkedAttendance: json['todayMarkedAttendance'] as int? ?? 0,
      todayPresentCount: json['todayPresentCount'] as int? ?? 0,
      todayAbsentCount: json['todayAbsentCount'] as int? ?? 0,
      todayPlatformAttendanceRate: json['todayPlatformAttendanceRate'] as int? ?? 0,
      districtBreakdown: (json['districtBreakdown'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [],
      planBreakdown: (json['planBreakdown'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [],
    );
  }
}

class SaasSchoolTenantModel {
  final String id;
  final String name;
  final String code;
  final String district;
  final String tehsil;
  final String circleOffice;
  final String headTeacherName;
  final String schoolType;
  final String subscriptionPlan;
  final String subscriptionStatus;
  final String approvalStatus;
  final int studentCount;
  final int boysCount;
  final int girlsCount;
  final int staffCount;
  final int todayPresentCount;
  final int todayMarkedCount;

  bool get isApproved => approvalStatus.toLowerCase() == 'approved';
  bool get isPending => approvalStatus.toLowerCase() == 'pending' || approvalStatus.toLowerCase() == 'pending_approval';
  bool get isSuspended => approvalStatus.toLowerCase() == 'suspended';
  bool get isRejected => approvalStatus.toLowerCase() == 'rejected';

  int get todayAttendancePercent =>
      todayMarkedCount > 0 ? ((todayPresentCount * 100) ~/ todayMarkedCount).clamp(0, 100) : 0;

  SaasSchoolTenantModel({
    required this.id,
    required this.name,
    required this.code,
    required this.district,
    required this.tehsil,
    this.circleOffice = 'ASDEO Circle Office',
    this.headTeacherName = 'Head Teacher',
    required this.schoolType,
    required this.subscriptionPlan,
    required this.subscriptionStatus,
    this.approvalStatus = 'approved',
    required this.studentCount,
    this.boysCount = 0,
    this.girlsCount = 0,
    required this.staffCount,
    this.todayPresentCount = 0,
    this.todayMarkedCount = 0,
  });

  factory SaasSchoolTenantModel.fromJson(Map<String, dynamic> json) {
    final total = json['student_count'] as int? ?? 0;
    final girls = json['girls_count'] as int? ?? 0;
    final boys = json['boys_count'] as int? ?? (total - girls).clamp(0, total);
    return SaasSchoolTenantModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
      district: json['district'] as String? ?? 'Peshawar',
      tehsil: json['tehsil'] as String? ?? 'City Peshawar',
      circleOffice: json['circle_office'] as String? ?? 'ASDEO Circle Office',
      headTeacherName: json['head_teacher_name'] as String? ?? 'Head Teacher',
      schoolType: json['school_type'] as String? ?? 'GPS',
      subscriptionPlan: json['subscription_plan'] as String? ?? 'free',
      subscriptionStatus: json['subscription_status'] as String? ?? 'active',
      approvalStatus: json['approval_status'] as String? ?? 'approved',
      studentCount: total,
      boysCount: boys,
      girlsCount: girls,
      staffCount: json['staff_count'] as int? ?? 0,
      todayPresentCount: json['today_present_count'] as int? ?? 0,
      todayMarkedCount: json['today_marked_count'] as int? ?? 0,
    );
  }
}
