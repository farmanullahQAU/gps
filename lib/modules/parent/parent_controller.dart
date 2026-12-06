import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/api_logger.dart';

class ParentProfileModel {
  final String id;
  final String cnic;
  final String name;
  final String? phone;
  final bool mustChangePassword;

  ParentProfileModel({
    required this.id,
    required this.cnic,
    required this.name,
    this.phone,
    this.mustChangePassword = false,
  });

  factory ParentProfileModel.fromJson(Map<String, dynamic> j) => ParentProfileModel(
        id: (j['id'] ?? '').toString(),
        cnic: (j['cnic'] ?? '').toString(),
        name: (j['name'] ?? 'Parent / Guardian').toString(),
        phone: j['phone']?.toString(),
        mustChangePassword: j['mustChangePassword'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'cnic': cnic,
        'name': name,
        'phone': phone,
        'mustChangePassword': mustChangePassword,
      };
}

class ParentChildModel {
  final String id;
  final String schoolId;
  final String schoolName;
  final String schoolCode;
  final String schoolPhone;
  final String className;
  final String sectionName;
  final String admissionNumber;
  final String rollNumber;
  final String fullName;
  final String fatherName;
  final String gender;
  final String dateOfBirth;
  final String? photoUrl;
  final String status;
  final String todayStatus;
  final String todayRemarks;
  final int monthPresent;
  final int monthAbsent;
  final int monthLeave;
  final int monthLate;
  final int monthTotal;
  final int monthPercentage;
  final List<Map<String, String>> recentAttendance;
  final List<Map<String, String>> leaveRequests;

  ParentChildModel({
    required this.id,
    required this.schoolId,
    required this.schoolName,
    required this.schoolCode,
    required this.schoolPhone,
    required this.className,
    required this.sectionName,
    required this.admissionNumber,
    required this.rollNumber,
    required this.fullName,
    required this.fatherName,
    required this.gender,
    required this.dateOfBirth,
    this.photoUrl,
    required this.status,
    required this.todayStatus,
    required this.todayRemarks,
    required this.monthPresent,
    required this.monthAbsent,
    required this.monthLeave,
    required this.monthLate,
    required this.monthTotal,
    required this.monthPercentage,
    required this.recentAttendance,
    this.leaveRequests = const [],
  });

  factory ParentChildModel.fromJson(Map<String, dynamic> j) {
    final ms = (j['monthSummary'] as Map<String, dynamic>?) ?? {};
    final recent = (j['recentAttendance'] as List<dynamic>? ?? [])
        .map((e) => {
              'date': (e['date'] ?? '').toString(),
              'status': (e['status'] ?? '').toString(),
              'remarks': (e['remarks'] ?? '').toString(),
            })
        .toList();
    final leaves = (j['leaveRequests'] as List<dynamic>? ?? [])
        .map((e) => {
              'id': (e['id'] ?? '').toString(),
              'fromDate': (e['fromDate'] ?? '').toString(),
              'toDate': (e['toDate'] ?? '').toString(),
              'reason': (e['reason'] ?? '').toString(),
              'status': (e['status'] ?? 'pending').toString(),
              'reviewerName': (e['reviewerName'] ?? '').toString(),
              'reviewerRemarks': (e['reviewerRemarks'] ?? '').toString(),
              'reviewedAt': (e['reviewedAt'] ?? '').toString(),
              'createdAt': (e['createdAt'] ?? '').toString(),
            })
        .toList();

    return ParentChildModel(
      id: (j['id'] ?? '').toString(),
      schoolId: (j['schoolId'] ?? '').toString(),
      schoolName: (j['schoolName'] ?? 'Government Primary School').toString(),
      schoolCode: (j['schoolCode'] ?? '').toString(),
      schoolPhone: (j['schoolPhone'] ?? '').toString(),
      className: (j['className'] ?? 'Class').toString(),
      sectionName: (j['sectionName'] ?? 'A').toString(),
      admissionNumber: (j['admissionNumber'] ?? '').toString(),
      rollNumber: (j['rollNumber'] ?? '').toString(),
      fullName: (j['fullName'] ?? '').toString(),
      fatherName: (j['fatherName'] ?? '').toString(),
      gender: (j['gender'] ?? 'male').toString(),
      dateOfBirth: (j['dateOfBirth'] ?? '').toString(),
      photoUrl: j['photoUrl']?.toString(),
      status: (j['status'] ?? 'active').toString(),
      todayStatus: (j['todayStatus'] ?? 'unmarked').toString(),
      todayRemarks: (j['todayRemarks'] ?? '').toString(),
      monthPresent: (ms['present'] as num?)?.toInt() ?? 0,
      monthAbsent: (ms['absent'] as num?)?.toInt() ?? 0,
      monthLeave: (ms['leave'] as num?)?.toInt() ?? 0,
      monthLate: (ms['late'] as num?)?.toInt() ?? 0,
      monthTotal: (ms['total'] as num?)?.toInt() ?? 0,
      monthPercentage: (ms['percentage'] as num?)?.toInt() ?? 0,
      recentAttendance: recent,
      leaveRequests: leaves,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'schoolId': schoolId,
        'schoolName': schoolName,
        'schoolCode': schoolCode,
        'schoolPhone': schoolPhone,
        'className': className,
        'sectionName': sectionName,
        'admissionNumber': admissionNumber,
        'rollNumber': rollNumber,
        'fullName': fullName,
        'fatherName': fatherName,
        'gender': gender,
        'dateOfBirth': dateOfBirth,
        'photoUrl': photoUrl,
        'status': status,
        'todayStatus': todayStatus,
        'todayRemarks': todayRemarks,
        'monthSummary': {
          'present': monthPresent,
          'absent': monthAbsent,
          'leave': monthLeave,
          'late': monthLate,
          'total': monthTotal,
          'percentage': monthPercentage,
        },
        'recentAttendance': recentAttendance,
        'leaveRequests': leaveRequests,
      };
}

/// Offline-first Parent Portal Controller supporting cross-school multi-child families via CNIC.
class ParentController extends GetxController {
  static const String baseUrl = 'https://api.maktabflow.com';
  static const _kParentTokenKey = 'parent_jwt_token';
  static const _kParentProfileKey = 'parent_profile_json';
  static const _kParentChildrenKey = 'parent_children_json';
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
  );

  final Rx<ParentProfileModel?> parentProfile = Rx<ParentProfileModel?>(null);
  final RxList<ParentChildModel> children = <ParentChildModel>[].obs;
  final RxInt selectedChildIndex = 0.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  ParentChildModel? get activeChild =>
      children.isEmpty ? null : children[selectedChildIndex.value.clamp(0, children.length - 1)];

  bool get isLoggedIn => parentProfile.value != null;

  Future<bool> loadCachedSession() async {
    try {
      final token = await _secureStorage.read(key: _kParentTokenKey);
      if (token == null || token.isEmpty) return false;
      final prefs = await SharedPreferences.getInstance();
      final pJson = prefs.getString(_kParentProfileKey);
      final cJson = prefs.getString(_kParentChildrenKey);
      if (pJson == null) return false;

      parentProfile.value = ParentProfileModel.fromJson(jsonDecode(pJson) as Map<String, dynamic>);
      if (cJson != null) {
        final list = jsonDecode(cJson) as List<dynamic>;
        children.assignAll(list.map((e) => ParentChildModel.fromJson(e as Map<String, dynamic>)));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _cacheSession(String token, ParentProfileModel profile, List<ParentChildModel> kids) async {
    try {
      await _secureStorage.write(key: _kParentTokenKey, value: token);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kParentProfileKey, jsonEncode(profile.toJson()));
    await prefs.setString(_kParentChildrenKey, jsonEncode(kids.map((e) => e.toJson()).toList()));
  }

  Future<bool> loginWithCnic({required String cnic, required String password}) async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final uri = Uri.parse('$baseUrl/api/v1/parent/login');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'cnic': cnic.trim(), 'password': password.trim()}),
          )
          .timeout(const Duration(seconds: 15));

      ApiLogger.logHttpError('POST', uri, res, tag: 'PARENT LOGIN');
      Map<String, dynamic> body = {};
      try {
        body = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {}

      if (res.statusCode == 200 && body['success'] == true) {
        final token = (body['token'] ?? '').toString();
        final profile = ParentProfileModel.fromJson(body['parent'] as Map<String, dynamic>);
        final kids = (body['children'] as List<dynamic>? ?? [])
            .map((e) => ParentChildModel.fromJson(e as Map<String, dynamic>))
            .toList();

        parentProfile.value = profile;
        children.assignAll(kids);
        selectedChildIndex.value = 0;
        await _cacheSession(token, profile, kids);
        registerFcmToken();
        return true;
      } else {
        errorMessage.value = (body['error'] ?? 'Sign in failed (HTTP ${res.statusCode}). Please try again.').toString();
        return false;
      }
    } catch (e) {
      ApiLogger.logException('POST', Uri.parse('$baseUrl/api/v1/parent/login'), e, tag: 'PARENT LOGIN');
      errorMessage.value = 'Network unavailable. Please check your internet connection.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Requests notification permission (politely after login) and registers FCM token for parent alerts.
  Future<void> registerFcmToken() async {
    try {
      await NotificationService.instance.requestNotificationPermission();
      final fcmToken = NotificationService.instance.fcmToken;
      final jwt = await _secureStorage.read(key: _kParentTokenKey);
      if (fcmToken == null || fcmToken.isEmpty || jwt == null || jwt.isEmpty) return;

      await http
          .post(
            Uri.parse('$baseUrl/api/v1/parent/register-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $jwt',
            },
            body: jsonEncode({'fcmToken': fcmToken}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<void> refreshDashboard() async {
    try {
      final token = await _secureStorage.read(key: _kParentTokenKey);
      if (token == null || token.isEmpty) return;

      final res = await http
          .get(
            Uri.parse('$baseUrl/api/v1/parent/dashboard'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final profile = ParentProfileModel.fromJson(body['parent'] as Map<String, dynamic>);
        final kids = (body['children'] as List<dynamic>? ?? [])
            .map((e) => ParentChildModel.fromJson(e as Map<String, dynamic>))
            .toList();

        parentProfile.value = profile;
        children.assignAll(kids);
        if (selectedChildIndex.value >= kids.length) {
          selectedChildIndex.value = 0;
        }
        await _cacheSession(token, profile, kids);
        registerFcmToken();
      }
    } catch (_) {
      // Offline: keep cached data seamlessly
    }
  }

  Future<bool> changePassword(String newPassword) async {
    if (newPassword.trim().length < 6) {
      Get.snackbar('Too Short', 'Password must be at least 6 characters.', snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    try {
      final token = await _secureStorage.read(key: _kParentTokenKey);
      if (token == null) return false;

      final res = await http
          .post(
            Uri.parse('$baseUrl/api/v1/parent/change-password'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'newPassword': newPassword.trim()}),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final p = parentProfile.value;
        if (p != null) {
          final updated = ParentProfileModel(
            id: p.id,
            cnic: p.cnic,
            name: p.name,
            phone: p.phone,
            mustChangePassword: false,
          );
          parentProfile.value = updated;
          await _cacheSession(token, updated, children.toList());
        }
        Get.snackbar(
          'Password Updated',
          'Your new password has been saved securely.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xFFDCFCE7),
          colorText: const Color(0xFF166534),
        );
        return true;
      }
    } catch (_) {}
    Get.snackbar('Error', 'Could not update password. Please check internet connection.', snackPosition: SnackPosition.BOTTOM);
    return false;
  }

  Future<bool> submitLeaveRequest({
    required String studentId,
    required String fromDate,
    required String toDate,
    required String reason,
  }) async {
    try {
      final token = await _secureStorage.read(key: _kParentTokenKey);
      if (token == null || token.isEmpty) return false;

      final res = await http
          .post(
            Uri.parse('$baseUrl/api/v1/parent/leave-request'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'studentId': studentId,
              'fromDate': fromDate,
              'toDate': toDate,
              'reason': reason.trim(),
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        await refreshDashboard();
        Get.snackbar(
          'Leave Request Sent',
          'Your leave request has been submitted to the school.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xFFDCFCE7),
          colorText: const Color(0xFF166534),
        );
        return true;
      }
    } catch (_) {}
    Get.snackbar(
      'Could Not Submit',
      'Please check your internet connection and try again.',
      snackPosition: SnackPosition.BOTTOM,
    );
    return false;
  }

  Future<void> logout() async {
    try {
      await _secureStorage.delete(key: _kParentTokenKey);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kParentProfileKey);
    await prefs.remove(_kParentChildrenKey);
    parentProfile.value = null;
    children.clear();
    selectedChildIndex.value = 0;
  }
}
