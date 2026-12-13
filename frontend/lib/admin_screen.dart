import 'package:flutter/material.dart';
import 'api_client.dart';
import 'auth_service.dart';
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
  final Set<String> selected = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.getAdminDashboard(),
        ApiClient.getPendingDoctorRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        stats = results[0] as Map<String, dynamic>;
        requests = (results[1] as List).cast<Map<String, dynamic>>();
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
    load();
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
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await AuthService.signOut();
                if (mounted) Navigator.pop(context);
              },
            ),
          ],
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
                : RefreshIndicator(
                    onRefresh: load,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        statsGrid(),
                        const SizedBox(height: 20),
                        const Text(
                          'طلبات الأطباء المعلقة',
                          style: TextStyle(
                              fontSize: 19, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        if (requests.isEmpty)
                          emptyHint('لا توجد طلبات أطباء بانتظار المراجعة.'),
                        ...requests.map(requestCard),
                      ],
                    ),
                  ),
        ),
        bottomNavigationBar: selected.isEmpty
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

  Widget statsGrid() {
    final s = stats ?? {};
    final tiles = [
      ('المرضى', s['totalPatients']),
      ('الأطباء', s['totalDoctors']),
      ('الحجوزات', s['totalAppointments']),
      ('الإيرادات', s['totalRevenue']),
      ('طلبات بانتظار الموافقة', s['pendingDoctorRequests']),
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
              Text('${t.$2 ?? '-'}',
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

  Widget requestCard(Map<String, dynamic> r) {
    final id = r['id']?.toString() ?? '';
    final isSelected = selected.contains(id);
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
