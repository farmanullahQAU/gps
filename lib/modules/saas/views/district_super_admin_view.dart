// lib/modules/saas/views/district_super_admin_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/saas_subscription_model.dart';
import '../../auth/auth_controller.dart';
import '../../auth/views/login_view.dart';
import '../../pdf_reports/pdf_generator_service.dart';
import '../../pdf_reports/pdf_reports_controller.dart';
import '../saas_controller.dart';

/// Executive KP E&SED Circle SDEO / District EDO Inspection & Oversight Portal
/// (دفتر سب ڈویژنل ایجوکیشن آفیسر / ڈسٹرکٹ ایجوکیشن آفیسر — محکمہ ابتدائی و ثانوی تعلیم خیبر پختونخوا)
class DistrictSuperAdminView extends StatefulWidget {
  final bool isStandalonePortal;
  const DistrictSuperAdminView({super.key, this.isStandalonePortal = false});

  @override
  State<DistrictSuperAdminView> createState() => _DistrictSuperAdminViewState();
}

class _DistrictSuperAdminViewState extends State<DistrictSuperAdminView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedTypeFilter = 'ALL'; // 'ALL' | 'GPS' | 'GGPS' | 'GCMPS'
  String _selectedStatusFilter = 'ALL'; // 'ALL' | 'APPROVED' | 'PENDING'

  @override
  void initState() {
    super.initState();
    final ctrl = Get.find<SaasController>();
    ctrl.loadPlatformOverview();
    ctrl.loadAllTenants();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SaasController>();
    final authCtrl = Get.find<AuthController>();
    final todayFormatted = DateFormat('EEEE, dd MMM yyyy').format(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D26),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SDEO / EDO Executive Portal',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: Colors.white),
            ),
            Text(
              'KP E&SED Circle & District Monitoring • $todayFormatted',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.78)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              controller.loadPlatformOverview();
              controller.loadAllTenants();
            },
            tooltip: 'Refresh Circle & District Intelligence',
          ),
          if (widget.isStandalonePortal)
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Sign Out',
              onPressed: () async {
                await authCtrl.logout();
                Get.offAll(() => const LoginView());
              },
            ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.allSchools.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final overview = controller.platformOverview.value;
        final allSchools = controller.allSchools;

        // Compute aggregated gender & attendance across filtered or all schools
        int calcBoys = overview?.totalBoys ?? 0;
        int calcGirls = overview?.totalGirls ?? 0;
        int calcTotalStd = overview?.totalStudents ?? 0;
        if (allSchools.isNotEmpty && (calcBoys + calcGirls == 0)) {
          calcBoys = allSchools.fold(0, (sum, s) => sum + s.boysCount);
          calcGirls = allSchools.fold(0, (sum, s) => sum + s.girlsCount);
          calcTotalStd = allSchools.fold(0, (sum, s) => sum + s.studentCount);
        }

        final filteredSchools = allSchools.where((s) {
          if (_selectedTypeFilter != 'ALL' && s.schoolType.toUpperCase() != _selectedTypeFilter) {
            return false;
          }
          if (_selectedStatusFilter == 'APPROVED' && !s.isApproved) return false;
          if (_selectedStatusFilter == 'PENDING' && !s.isPending) return false;
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return s.name.toLowerCase().contains(q) ||
              s.code.toLowerCase().contains(q) ||
              s.district.toLowerCase().contains(q) ||
              s.tehsil.toLowerCase().contains(q) ||
              s.circleOffice.toLowerCase().contains(q) ||
              s.headTeacherName.toLowerCase().contains(q);
        }).toList();

        return RefreshIndicator(
          color: AppColors.primaryDark,
          onRefresh: () async {
            await controller.loadPlatformOverview();
            await controller.loadAllTenants();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Official KP E&SED SDEO/EDO Executive Banner
                _buildExecutiveBanner(authCtrl),
                const SizedBox(height: 16),

                // 2. Primary KPI Cards (Total Schools, Total Enrollment, Faculty, Attendance %)
                if (overview != null) _buildPrimaryKpiGrid(overview, calcTotalStd),
                const SizedBox(height: 14),

                // 3. KPK Gender Parity & Daily Attendance Split Card (Male / Boys vs Female / Girls)
                _buildGenderAndAttendanceBreakdownCard(
                  totalStudents: calcTotalStd,
                  boysCount: calcBoys,
                  girlsCount: calcGirls,
                  presentToday: overview?.todayPresentCount ?? 0,
                  absentToday: overview?.todayAbsentCount ?? 0,
                  markedToday: overview?.todayMarkedAttendance ?? 0,
                ),
                const SizedBox(height: 18),

                // 4. Quick SDEO Inspection Actions (Generate Current School SDEO Report / Inspect)
                _buildQuickInspectionActionsCard(context),
                const SizedBox(height: 20),

                // 5. District Breakdown Chips
                if (overview != null && overview.districtBreakdown.isNotEmpty) ...[
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'CIRCLE & DISTRICT DISTRIBUTION (حلقہ و ضلع وار اسکولز)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF475569),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: overview.districtBreakdown.map((d) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_city_rounded, size: 14, color: Color(0xFF0F5132)),
                            const SizedBox(width: 6),
                            Text(
                              '${d['district'] ?? 'Peshawar'}: ${d['school_count']} School(s)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                ],

                // 6. School Directory Header, Filter Chips & Search Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'SCHOOLS UNDER JURISDICTION (زیرِ نگرانی اسکولز)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF334155),
                        letterSpacing: 0.4,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${filteredSchools.length} of ${allSchools.length} Schools',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF166534)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Search Field
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search by School Name, EMIS Code, Circle, Head Teacher...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF0F5132)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),

                // School Type & Approval Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterPill('All Schools', _selectedTypeFilter == 'ALL', () => setState(() => _selectedTypeFilter = 'ALL')),
                      const SizedBox(width: 6),
                      _filterPill('GPS (Boys)', _selectedTypeFilter == 'GPS', () => setState(() => _selectedTypeFilter = 'GPS')),
                      const SizedBox(width: 6),
                      _filterPill('GGPS (Girls)', _selectedTypeFilter == 'GGPS', () => setState(() => _selectedTypeFilter = 'GGPS')),
                      const SizedBox(width: 6),
                      _filterPill('GCMPS', _selectedTypeFilter == 'GCMPS', () => setState(() => _selectedTypeFilter = 'GCMPS')),
                      const SizedBox(width: 10),
                      _filterPill(
                        'Pending Approval',
                        _selectedStatusFilter == 'PENDING',
                        () => setState(() => _selectedStatusFilter = _selectedStatusFilter == 'PENDING' ? 'ALL' : 'PENDING'),
                        activeColor: const Color(0xFFB45309),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Schools Cards List
                if (filteredSchools.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.domain_disabled_rounded, size: 38, color: Color(0xFF94A3B8)),
                        SizedBox(height: 8),
                        Text(
                          'No schools match the current filter criteria.',
                          style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                else
                  ...filteredSchools.map((school) => _buildSchoolInspectionCard(context, controller, school)),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _filterPill(String label, bool active, VoidCallback onTap, {Color activeColor = const Color(0xFF0F5132)}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? activeColor : const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildExecutiveBanner(AuthController authCtrl) {
    final user = authCtrl.currentUser.value;
    final officerName = (user?.name.trim().isNotEmpty == true) ? user!.name : 'Circle SDEO / District EDO';
    final officerRole = (user?.designation?.trim().isNotEmpty == true)
        ? user!.designation!
        : 'Sub-Divisional / District Education Officer (KP E&SED)';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B3B24), Color(0xFF14532D), Color(0xFF166534)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B3B24).withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.4)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_rounded, color: Colors.amberAccent, size: 14),
                    SizedBox(width: 5),
                    Text(
                      'GOVT OF KHYBER PAKHTUNKHWA • E&SED',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              const Text(
                'دفتر معائنہ و نگرانی',
                style: TextStyle(
                  color: Color(0xFFA7F3D0),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            officerName,
            style: const TextStyle(color: Colors.white, fontSize: 18.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            officerRole,
            style: const TextStyle(color: Color(0xFFD1FAE5), fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Monitor real-time Male (Boys) & Female (Girls) enrollment, daily teacher & pupil attendance, and switch into any school for full register inspection.',
                    style: TextStyle(color: Colors.white, fontSize: 11.2, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryKpiGrid(SaasPlatformOverviewModel overview, int totalStudents) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.65,
      children: [
        _kpiCard(
          label: 'Total Schools',
          urdu: 'کل اسکولز',
          value: '${overview.totalSchools}',
          icon: Icons.account_balance_rounded,
          color: const Color(0xFF0F5132),
          subtext: 'Active EMIS Institutions',
        ),
        _kpiCard(
          label: 'Total Enrollment',
          urdu: 'کل تعداد طلباء',
          value: '$totalStudents',
          icon: Icons.groups_rounded,
          color: const Color(0xFF1D4ED8),
          subtext: 'Boys: ${overview.totalBoys} • Girls: ${overview.totalGirls}',
        ),
        _kpiCard(
          label: 'Teaching Staff',
          urdu: 'کل اساتذہ و عملہ',
          value: '${overview.totalStaff}',
          icon: Icons.badge_rounded,
          color: const Color(0xFF7C3AED),
          subtext: 'PSHT / SPST / PST Faculty',
        ),
        _kpiCard(
          label: 'Attendance Rate',
          urdu: 'فیصد حاضری',
          value: '${overview.todayPlatformAttendanceRate}%',
          icon: Icons.pie_chart_rounded,
          color: const Color(0xFFD97706),
          subtext: '${overview.todayMarkedAttendance} Marked Today',
        ),
      ],
    );
  }

  Widget _kpiCard({
    required String label,
    required String urdu,
    required String value,
    required IconData icon,
    required Color color,
    required String subtext,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '$label ($urdu)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: color),
          ),
          Text(
            subtext,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
          ),
        ],
      ),
    );
  }

  Widget _buildGenderAndAttendanceBreakdownCard({
    required int totalStudents,
    required int boysCount,
    required int girlsCount,
    required int presentToday,
    required int absentToday,
    required int markedToday,
  }) {
    final boysPct = totalStudents > 0 ? ((boysCount / totalStudents) * 100).toStringAsFixed(1) : '0.0';
    final girlsPct = totalStudents > 0 ? ((girlsCount / totalStudents) * 100).toStringAsFixed(1) : '0.0';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'KPK GENDER ENROLLMENT BREAKDOWN (طلبہ و طالبات کی تفصیل)',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F5132)),
              ),
              Icon(Icons.wc_rounded, size: 18, color: Color(0xFF0F5132)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Boys (Male) Box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1D4ED8).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.boy_rounded, color: Color(0xFF1D4ED8), size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Male / Boys (طلبہ)',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF1E40AF)),
                            ),
                            Text(
                              '$boysCount',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8)),
                            ),
                            Text(
                              '$boysPct% of Roll',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF3B82F6)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Girls (Female) Box
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF2F8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFBCFE8)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFBE185D).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.girl_rounded, color: Color(0xFFBE185D), size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Female / Girls (طالبات)',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF9D174D)),
                            ),
                            Text(
                              '$girlsCount',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFBE185D)),
                            ),
                            Text(
                              '$girlsPct% of Roll',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFDB2777)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Proportional Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  Expanded(
                    flex: boysCount > 0 ? boysCount : 1,
                    child: Container(color: const Color(0xFF2563EB)),
                  ),
                  Expanded(
                    flex: girlsCount > 0 ? girlsCount : (totalStudents == 0 ? 1 : 0),
                    child: Container(color: const Color(0xFFDB2777)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Today Present: $presentToday',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF166534)),
              ),
              Text(
                'Today Absent: $absentToday',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
              ),
              Text(
                'Total Marked: $markedToday',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickInspectionActionsCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.assignment_turned_in_rounded, size: 18, color: Color(0xFF0F5132)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Official SDEO / ASDEO Inspection Reports (رپورٹ برائے معائنہ)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F5132)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Generate the official class-wise Male/Female Enrollment & Attendance Summary PDF or Monthly Goshwara for the active school.',
            style: TextStyle(fontSize: 11.2, color: Color(0xFF166534)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5132),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                  label: const Text(
                    'SDEO Gender & Attendance PDF',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                  onPressed: () {
                    if (Get.isRegistered<PdfReportsController>()) {
                      final reportCtrl = Get.find<PdfReportsController>();
                      reportCtrl.selectedReportType.value = ReportType.administrativeSummary;
                      reportCtrl.previewPdf();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F5132),
                    side: const BorderSide(color: Color(0xFF0F5132), width: 1.3),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.table_chart_rounded, size: 16),
                  label: const Text(
                    'Monthly Goshwara PDF',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                  onPressed: () {
                    if (Get.isRegistered<PdfReportsController>()) {
                      final reportCtrl = Get.find<PdfReportsController>();
                      reportCtrl.selectedReportType.value = ReportType.monthlyGoshwara;
                      reportCtrl.previewPdf();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSchoolInspectionCard(
    BuildContext context,
    SaasController controller,
    SaasSchoolTenantModel school,
  ) {
    Color statusBg;
    Color statusFg;
    String statusLabel;

    if (school.isPending) {
      statusBg = const Color(0xFFFEF3C7);
      statusFg = const Color(0xFFB45309);
      statusLabel = 'PENDING APPROVAL';
    } else if (school.isSuspended) {
      statusBg = const Color(0xFFFEE2E2);
      statusFg = const Color(0xFFB91C1C);
      statusLabel = 'SUSPENDED';
    } else if (school.isRejected) {
      statusBg = const Color(0xFFF3F4F6);
      statusFg = const Color(0xFF4B5563);
      statusLabel = 'REJECTED';
    } else {
      statusBg = const Color(0xFFDCFCE7);
      statusFg = const Color(0xFF15803D);
      statusLabel = 'ACTIVE • VERIFIED';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: school.isPending ? const Color(0xFFFBBF24) : const Color(0xFFE2E8F0),
          width: school.isPending ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 5, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Emblem + School Name + EMIS + Status Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: school.isPending ? const Color(0xFFFEF3C7) : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.school_rounded,
                  color: school.isPending ? const Color(0xFFB45309) : const Color(0xFF0F5132),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            'EMIS: ${school.code} • ${school.schoolType}',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF334155)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      school.name,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${school.district} • ${school.tehsil} • ${school.circleOffice}',
                      style: const TextStyle(fontSize: 11.2, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 9.2, fontWeight: FontWeight.w800, color: statusFg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Middle Metrics Grid: Total Students | Boys | Girls | Staff | Today's Attendance
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _schoolMiniStat('Total Roll', '${school.studentCount}', const Color(0xFF0F172A)),
                _vDivider(),
                _schoolMiniStat('Boys (طلبہ)', '${school.boysCount}', const Color(0xFF1D4ED8)),
                _vDivider(),
                _schoolMiniStat('Girls (طالبات)', '${school.girlsCount}', const Color(0xFFBE185D)),
                _vDivider(),
                _schoolMiniStat('Staff', '${school.staffCount}', const Color(0xFF7C3AED)),
                _vDivider(),
                _schoolMiniStat(
                  'Today Att.',
                  school.todayMarkedCount > 0
                      ? '${school.todayPresentCount}/${school.todayMarkedCount} (${school.todayAttendancePercent}%)'
                      : 'Unmarked',
                  school.todayMarkedCount > 0 ? const Color(0xFF15803D) : const Color(0xFF64748B),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Bottom Action Row: Head Teacher Name + Approve/Reject or Inspect Portal Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, size: 15, color: Color(0xFF64748B)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'HT: ${school.headTeacherName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),
              if (school.isPending) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => _confirmRejectSchool(context, controller, school),
                      child: const Text('Reject', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => _confirmApproveSchool(context, controller, school),
                      icon: const Icon(Icons.check_circle_rounded, size: 14),
                      label: const Text('Approve', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ] else ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5132),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  onPressed: () => _confirmSwitchSchool(context, controller, school),
                  icon: const Icon(Icons.visibility_rounded, size: 14),
                  label: const Text('Inspect Registers', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _schoolMiniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

  Widget _vDivider() => Container(width: 1, height: 22, color: const Color(0xFFE2E8F0));

  void _confirmApproveSchool(BuildContext context, SaasController controller, SaasSchoolTenantModel school) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A)),
            SizedBox(width: 10),
            Text('Approve School?'),
          ],
        ),
        content: Text(
          'Approve "${school.name}" (${school.code}) for active operation? Staff and administrators will be granted instant login access.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await controller.approveSchool(school.id);
            },
            child: const Text('Confirm Approval'),
          ),
        ],
      ),
    );
  }

  void _confirmRejectSchool(BuildContext context, SaasController controller, SaasSchoolTenantModel school) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cancel_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 10),
            Text('Reject Registration?'),
          ],
        ),
        content: Text(
          'Reject registration request for "${school.name}" (${school.code})?',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await controller.rejectSchool(school.id);
            },
            child: const Text('Reject School'),
          ),
        ],
      ),
    );
  }

  void _confirmSwitchSchool(BuildContext context, SaasController controller, SaasSchoolTenantModel school) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.fact_check_rounded, color: Color(0xFF0F5132)),
            SizedBox(width: 10),
            Text('Inspect School Registers?'),
          ],
        ),
        content: Text(
          'Open "${school.name}" (EMIS: ${school.code}) to inspect class-wise registers, Male/Female breakdown, Monthly Goshwara, and teacher attendance logs?',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5132), foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await controller.switchSchoolTenant(school);
              if (!widget.isStandalonePortal) {
                Get.back();
              }
            },
            child: const Text('Open School Registers'),
          ),
        ],
      ),
    );
  }
}
