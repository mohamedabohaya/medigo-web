import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'api_client.dart';
import 'app_image_helper.dart';
import 'auth_service.dart';
import 'main.dart';
import 'responsive.dart';

/// The admin panel — the piece the original app never had at all (see the
/// analysis doc: no admin screen, no real approval flow). Reached today at
/// the `/admin` route; there's no link to it from the patient/doctor UI on
/// purpose, same as most real admin panels.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Map<String, dynamic>? stats;
  List<Map<String, dynamic>> requests = [];
  int requestsTotal = 0;
  int requestsPage = 1;
  static const int requestsPageSize = 10;
  String requestsStatus = 'pending';
  String requestsSort = 'createdAt';
  String requestsOrder = 'desc';
  final TextEditingController requestsSearch = TextEditingController();

  List<Map<String, dynamic>> users = [];
  int usersTotal = 0;
  int usersPage = 1;
  static const int usersPageSize = 10;
  String? usersRole;
  final TextEditingController usersSearch = TextEditingController();

  int tabIndex = 0;
  final Set<String> selected = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    requestsSearch.dispose();
    usersSearch.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.getAdminDashboard(),
        ApiClient.listDoctorRequests(
          status: requestsStatus,
          q: requestsSearch.text.trim().isEmpty ? null : requestsSearch.text.trim(),
          sort: requestsSort,
          order: requestsOrder,
          page: requestsPage,
          pageSize: requestsPageSize,
        ),
        ApiClient.listAdminUsers(
          role: usersRole,
          q: usersSearch.text.trim().isEmpty ? null : usersSearch.text.trim(),
          page: usersPage,
          pageSize: usersPageSize,
        ),
      ]);
      if (!mounted) return;
      final requestsResult = results[1];
      final usersResult = results[2];
      setState(() {
        stats = results[0];
        requests = (requestsResult['items'] as List).cast<Map<String, dynamic>>();
        requestsTotal = requestsResult['total'] as int;
        users = (usersResult['items'] as List).cast<Map<String, dynamic>>();
        usersTotal = usersResult['total'] as int;
        selected.removeWhere((id) => !requests.any((r) => r['id'] == id));
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'تعذر تحميل لوحة التحكم (هل حسابك مسؤول؟).\n$e';
        loading = false;
      });
    }
  }

  Future<void> bulkApprove() async {
    if (selected.isEmpty) return;
    final result = await ApiClient.bulkApproveDoctorRequests(selected.toList());
    await _showResult('تمت الموافقة', result);
    selected.clear();
    load();
  }

  Future<void> bulkReject() async {
    if (selected.isEmpty) return;
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('رفض الطلبات المحددة'),
          content: TextField(
            controller: reasonController,
            decoration: const InputDecoration(hintText: 'سبب الرفض (اختياري)'),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('رفض', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    final result = await ApiClient.bulkRejectDoctorRequests(
      selected.toList(),
      reason: reasonController.text.trim(),
    );
    await _showResult('تم الرفض', result);
    selected.clear();
    load();
  }

  Future<void> deleteRequest(Map<String, dynamic> r) async {
    final confirmed = await _confirmDelete(
      'حذف الطلب',
      'هل تريد حذف طلب "${r['name']}" نهائياً؟',
    );
    if (confirmed != true) return;
    await ApiClient.deleteDoctorRequest(r['id'].toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حذف الطلب')));
    load();
  }

  Future<void> deleteUser(Map<String, dynamic> u) async {
    final confirmed = await _confirmDelete(
      'حذف المستخدم',
      'هل تريد حذف حساب "${u['name']}" نهائياً؟',
    );
    if (confirmed != true) return;
    try {
      await ApiClient.deleteAdminUser(u['id'].toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم حذف المستخدم')));
      load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.friendlyMessage)),
      );
    }
  }

  Future<bool?> _confirmDelete(String title, String message) {
    return showDialog<bool>(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showResult(String title, Map<String, dynamic> result) async {
    final processed = (result['processed'] as List).length;
    final skipped = (result['skipped'] as List);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$title: $processed'
          '${skipped.isNotEmpty ? ' — تم تجاوز ${skipped.length} (راجع السبب في كل طلب)' : ''}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xffF4F6F9),
        appBar: AppBar(
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
          title: const Text('لوحة تحكم الأدمن'),
          centerTitle: true,
          actions: [
            // RefreshIndicator's pull-to-refresh gesture is unreliable with
            // a mouse on web — this is the only reliable way to see newly
            // submitted doctor requests without a full page reload.
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'تحديث',
              onPressed: loading ? null : load,
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await AuthService.signOut();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const HomeScreen()),
                  (route) => false,
                );
              },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: Row(
              children: [
                tabButton('طلبات الأطباء', 0),
                tabButton('المستخدمون', 1),
              ],
            ),
          ),
        ),
        body: CenteredContent(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    )
                  : IndexedStack(
                      index: tabIndex,
                      children: [requestsTab(), usersTab()],
                    ),
        ),
        bottomNavigationBar: tabIndex != 0 || selected.isEmpty
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                          ),
                          onPressed: bulkReject,
                          icon: const Icon(Icons.close),
                          label: Text('رفض (${selected.length})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green),
                          onPressed: bulkApprove,
                          icon: const Icon(Icons.check, color: Colors.white),
                          label: Text(
                            'قبول (${selected.length})',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget tabButton(String label, int index) {
    final active = tabIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tabIndex = index),
        child: Container(
          alignment: Alignment.center,
          height: 44,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? Colors.white : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget requestsTab() {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          statsGrid(),
          const SizedBox(height: 12),
          statsChart(),
          const SizedBox(height: 20),
          const Text(
            'طلبات الأطباء',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          requestsToolbar(),
          const SizedBox(height: 10),
          if (requests.isEmpty)
            emptyHint('لا توجد طلبات مطابقة.'),
          ...requests.map(requestCard),
          const SizedBox(height: 10),
          pager(
            page: requestsPage,
            total: requestsTotal,
            pageSize: requestsPageSize,
            onChanged: (p) {
              setState(() => requestsPage = p);
              load();
            },
          ),
        ],
      ),
    );
  }

  Widget requestsToolbar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: requestsSearch,
                decoration: InputDecoration(
                  hintText: 'بحث بالاسم أو التخصص',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) {
                  requestsPage = 1;
                  load();
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                requestsPage = 1;
                load();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DropdownButton<String>(
              value: requestsStatus,
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('بانتظار المراجعة')),
                DropdownMenuItem(value: 'approved', child: Text('مقبول')),
                DropdownMenuItem(value: 'rejected', child: Text('مرفوض')),
              ],
              onChanged: (v) {
                setState(() {
                  requestsStatus = v ?? 'pending';
                  requestsPage = 1;
                });
                load();
              },
            ),
            DropdownButton<String>(
              value: requestsSort,
              items: const [
                DropdownMenuItem(value: 'createdAt', child: Text('ترتيب: الأحدث')),
                DropdownMenuItem(value: 'name', child: Text('ترتيب: الاسم')),
                DropdownMenuItem(value: 'specialty', child: Text('ترتيب: التخصص')),
              ],
              onChanged: (v) {
                setState(() => requestsSort = v ?? 'createdAt');
                load();
              },
            ),
            IconButton(
              icon: Icon(requestsOrder == 'desc'
                  ? Icons.arrow_downward
                  : Icons.arrow_upward),
              tooltip: 'اتجاه الترتيب',
              onPressed: () {
                setState(
                    () => requestsOrder = requestsOrder == 'desc' ? 'asc' : 'desc');
                load();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget usersTab() {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: usersSearch,
                  decoration: InputDecoration(
                    hintText: 'بحث بالاسم أو البريد أو الهاتف',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) {
                    usersPage = 1;
                    load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () {
                  usersPage = 1;
                  load();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButton<String?>(
            value: usersRole,
            hint: const Text('كل الأدوار'),
            items: const [
              DropdownMenuItem(value: null, child: Text('كل الأدوار')),
              DropdownMenuItem(value: 'PATIENT', child: Text('مريض')),
              DropdownMenuItem(value: 'DOCTOR', child: Text('طبيب')),
              DropdownMenuItem(value: 'ADMIN', child: Text('أدمن')),
            ],
            onChanged: (v) {
              setState(() {
                usersRole = v;
                usersPage = 1;
              });
              load();
            },
          ),
          const SizedBox(height: 10),
          if (users.isEmpty) emptyHint('لا يوجد مستخدمون مطابقون.'),
          ...users.map(userCard),
          const SizedBox(height: 10),
          pager(
            page: usersPage,
            total: usersTotal,
            pageSize: usersPageSize,
            onChanged: (p) {
              setState(() => usersPage = p);
              load();
            },
          ),
        ],
      ),
    );
  }

  Widget userCard(Map<String, dynamic> u) {
    final roleLabel = switch (u['role']) {
      'DOCTOR' => 'طبيب',
      'ADMIN' => 'أدمن',
      _ => 'مريض',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u['name']?.toString() ?? 'بدون اسم',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('$roleLabel — ${u['email'] ?? u['phone'] ?? ''}',
                    style: TextStyle(color: Colors.grey.shade600)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'حذف المستخدم',
            onPressed: () => deleteUser(u),
          ),
        ],
      ),
    );
  }

  Widget pager({
    required int page,
    required int total,
    required int pageSize,
    required ValueChanged<int> onChanged,
  }) {
    final lastPage = total == 0 ? 1 : ((total - 1) ~/ pageSize) + 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: page > 1 ? () => onChanged(page - 1) : null,
        ),
        Text('صفحة $page من $lastPage ($total نتيجة)'),
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: page < lastPage ? () => onChanged(page + 1) : null,
        ),
      ],
    );
  }

  Widget statsGrid() {
    final s = stats ?? {};
    final revenue = double.tryParse('${s['totalRevenue'] ?? 0}') ?? 0;
    final tiles = [
      ('المرضى', '${s['totalPatients'] ?? '-'}'),
      ('الأطباء', '${s['totalDoctors'] ?? '-'}'),
      ('الحجوزات', '${s['totalAppointments'] ?? '-'}'),
      ('طلبات بانتظار الموافقة', '${s['pendingDoctorRequests'] ?? '-'}'),
      ('إجمالي الإيرادات', revenue == 0 ? '-' : revenue.toStringAsFixed(0)),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: tiles.map((t) {
        return Container(
          width: 160,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.$2,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(t.$1, style: TextStyle(color: Colors.grey.shade600)),
            ],
          ),
        );
      }).toList(),
    );
  }

  // Requirement 11: a real chart over the backend's own aggregate counts,
  // not another plain-text tile.
  Widget statsChart() {
    final s = stats ?? {};
    final bars = [
      ('مرضى', (s['totalPatients'] as num?)?.toDouble() ?? 0, Colors.blue),
      ('أطباء', (s['totalDoctors'] as num?)?.toDouble() ?? 0, Colors.green),
      ('حجوزات', (s['totalAppointments'] as num?)?.toDouble() ?? 0,
          Colors.orange),
    ];
    final maxVal = bars.map((b) => b.$2).fold<double>(1, (a, b) => a > b ? a : b);

    return Container(
      width: double.infinity,
      height: 220,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('نظرة عامة', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Expanded(
            child: BarChart(
              BarChartData(
                maxY: maxVal * 1.2,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= bars.length) return const SizedBox();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(bars[i].$1,
                              style: const TextStyle(fontSize: 12)),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < bars.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: bars[i].$2,
                        color: bars[i].$3,
                        width: 28,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget requestCard(Map<String, dynamic> r) {
    final id = r['id']?.toString() ?? '';
    final isSelected = selected.contains(id);
    final canSelect = requestsStatus == 'pending';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isSelected ? Border.all(color: Colors.blue, width: 2) : null,
      ),
      child: Row(
        children: [
          if (canSelect)
            Checkbox(
              value: isSelected,
              onChanged: (v) => setState(() {
                if (v == true) {
                  selected.add(id);
                } else {
                  selected.remove(id);
                }
              }),
            ),
          Expanded(
            child: InkWell(
              onTap: () => showRequestDetails(r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r['name']?.toString() ?? 'بدون اسم',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(r['specialty']?.toString() ?? '',
                      style: TextStyle(color: Colors.grey.shade600)),
                  if ((r['phone'] ?? '').toString().isNotEmpty)
                    Text('الهاتف: ${r['phone']}',
                        style: TextStyle(color: Colors.grey.shade600)),
                  if ((r['email'] ?? '').toString().isNotEmpty)
                    Text('البريد: ${r['email']}',
                        style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline, color: Colors.blue),
            tooltip: 'عرض كل البيانات',
            onPressed: () => showRequestDetails(r),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'حذف الطلب',
            onPressed: () => deleteRequest(r),
          ),
        ],
      ),
    );
  }

  void showRequestDetails(Map<String, dynamic> r) {
    final fields = <String, String>{
      'الاسم': 'name',
      'التخصص': 'specialty',
      'الهاتف': 'phone',
      'البريد الإلكتروني': 'email',
      'رقم الهوية / جواز السفر': 'nationalId',
      'تاريخ الميلاد': 'birthDate',
      'الجنس': 'gender',
      'الجامعة': 'university',
      'سنة التخرج': 'graduationYear',
      'رقم الترخيص': 'licenseNo',
      'سنوات الخبرة': 'experienceYears',
      'جهة العمل الحالية': 'currentWork',
    };
    showDialog(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(r['name']?.toString() ?? 'بيانات الطلب'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in fields.entries)
                    if ((r[entry.value] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.key,
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey.shade600)),
                            Text(r[entry.value].toString(),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                  attachmentsSection(r),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  Widget attachmentsSection(Map<String, dynamic> r) {
    final docs = <String, String>{
      'الصورة الشخصية': 'personalPhoto',
      'الهوية / جواز السفر': 'nationalIdPhoto',
      'شهادة التخرج': 'graduationCertificate',
      'ترخيص مزاولة المهنة': 'licensePhoto',
      'شهادات الخبرة': 'experienceCertificate',
    };
    final present = docs.entries.where((e) => (r[e.value] ?? '').toString().isNotEmpty).toList();
    if (present.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('لم يتم إرفاق أي مستندات',
            style: TextStyle(color: Colors.grey.shade600)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const Text('المستندات المرفقة', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: present.map((e) {
              return GestureDetector(
                onTap: () => AppImageHelper.showPreview(context, r[e.value].toString()),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 80,
                        height: 80,
                        child: AppImageHelper.image(r[e.value].toString(), fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 80,
                      child: Text(e.key,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget emptyHint(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600)),
      );
}
