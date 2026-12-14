import 'package:flutter/material.dart';

import 'api_client.dart';
import 'doctor_adapter.dart';
import 'doctor_dashboard_adapter.dart';
import 'patient_booking_details_screen.dart';
import 'doctor_details_screen.dart';
import 'patient_question_details_screen.dart';
import 'responsive.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => AppointmentsScreenState();
}

class AppointmentsScreenState extends State<AppointmentsScreen> {
  late Future<List<Map<String, dynamic>>> itemsFuture;

  @override
  void initState() {
    super.initState();
    itemsFuture = loadItems();
  }

  Future<List<Map<String, dynamic>>> loadItems() async {
    // Fetched independently: a failure fetching one (e.g. a transient
    // Firestore error on the questions side) shouldn't blank out the
    // appointments the other call already got back, and vice versa.
    final results = await Future.wait([
      ApiClient.listMyAppointmentsAsPatient().catchError((_) => <Map<String, dynamic>>[]),
      ApiClient.getMyQuestions().catchError((_) => <Map<String, dynamic>>[]),
    ]);

    final appointments = adaptAppointmentListForPatient(results[0])
        .map((e) => {...e, 'recordType': 'appointment'})
        .toList();
    final questions = results[1]
        .map((e) => {...e, 'recordType': 'question'})
        .toList();

    final items = [...appointments, ...questions];
    items.sort((a, b) {
      final at = a['createdAtDateTime'] as DateTime? ?? _questionTime(a);
      final bt = b['createdAtDateTime'] as DateTime? ?? _questionTime(b);
      if (at == null || bt == null) return 0;
      return bt.compareTo(at);
    });
    return items;
  }

  DateTime? _questionTime(Map<String, dynamic> item) {
    final v = item['createdAt'];
    if (v is String) return DateTime.tryParse(v);
    if (v is Map) {
      final seconds = v['_seconds'] ?? v['seconds'];
      if (seconds is num) {
        return DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());
      }
    }
    return null;
  }

  void reload() => setState(() {
        itemsFuture = loadItems();
      });

  Future<void> cancelAppointment(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text("تأكيد"),
          content: const Text("هل تريد إلغاء الحجز؟"),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("لا")),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("نعم")),
          ],
        ),
      ),
    );

    if (ok != true) return;

    try {
      await ApiClient.cancelAppointment(id);
      if (!mounted) return;
      reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحجز')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إلغاء الحجز: $e')),
      );
    }
  }


  Future<void> rebookAppointment(Map<String, dynamic> item) async {
    final doctorId = item['doctorId']?.toString() ?? '';
    Map<String, dynamic>? doctor;
    if (doctorId.isNotEmpty) {
      try {
        doctor = adaptDoctorProfile(await ApiClient.getDoctorById(doctorId));
      } catch (_) {}
    }
    doctor ??= {
      'id': doctorId,
      'doctorId': doctorId,
      'name': item['doctorName'],
      'mainSpecialty': item['doctorSpecialty'],
      'personalImage': item['doctorImage'] ?? '',
      'clinicVisitPrice': item['price'],
      'homeVisitPrice': item['price'],
      'phonePrice': item['price'],
      'price': item['price'],
      'fullAddress': item['location'] ?? '',
    };
    final type = item['serviceType']?.toString() ?? 'clinic';
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DoctorDetailsScreen(doctor: doctor!, serviceType: type),
      ),
    );
  }

  Future<void> rateAppointment(Map<String, dynamic> item, int rating) async {
    final appointmentId = item['id']?.toString() ?? '';
    if (appointmentId.isEmpty) return;

    try {
      await ApiClient.rateAppointment(appointmentId: appointmentId, score: rating);
      if (!mounted) return;
      reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال التقييم')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إرسال التقييم: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        body: CenteredContent(
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 20),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    "معاملاتي",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: itemsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Text('تعذر تحميل المعاملات: ${snapshot.error}',
                              style: const TextStyle(color: Colors.red)),
                        );
                      }

                      final items = snapshot.data ?? [];
                      if (items.isEmpty) {
                        return emptyHint('لا توجد معاملات أو حجوزات حتى الآن');
                      }

                      return ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          if (item['recordType'] == 'question') {
                            return questionCard(item);
                          }
                          return appointmentCard(item);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget appointmentCard(Map<String, dynamic> item) {
    final status = item['status']?.toString() ?? 'booked';
    final type = item['serviceType']?.toString() ?? 'clinic';
    final rated = item['rated'] == true || (item['rating'] ?? 0) != 0;
    final rating = ((item['rating'] ?? 0) as num).toInt();
    final doctorName = item['doctorName']?.toString() ?? 'دكتور';
    final specialty = item['doctorSpecialty']?.toString() ?? 'تخصص عام';
    final appointmentDate = item['appointmentDate']?.toString() ?? '';
    final appointmentTime = item['date']?.toString() ?? 'لم يحدد';

    // No card-wide tap-to-open-details gesture here: nesting it around
    // the cancel button and rating stars below made taps on those land
    // on whichever GestureDetector won the gesture arena instead of
    // reliably calling cancelAppointment/rateAppointment. Each action
    // already has its own explicit button ("عرض التفاصيل" included).
    return Container(
        margin: const EdgeInsets.only(bottom: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black12.withOpacity(0.05), blurRadius: 10)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  statusWidget(status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${serviceTitle(type)} $appointmentDate ${appointmentTime.replaceAll('من', '-').replaceAll('إلى', '-')}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: status == 'cancelled' ? Colors.red : Colors.grey.shade800, fontWeight: FontWeight.w600),
                    ),
                  ),
                  serviceIcon(type),
                ],
              ),
            ),
            const Divider(height: 1),
            InkWell(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PatientBookingDetailsScreen(item: item)),
                );
                reload();
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.blue.shade100,
                      child: const Icon(Icons.person, color: Colors.blue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(doctorName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text(specialty, style: const TextStyle(color: Colors.grey, fontSize: 16)),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Row(
                children: [
                  if (status == 'done') ...[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => rebookAppointment(item),
                        child: button('احجز مرة أخرى', Colors.blue.shade50, Colors.blue),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: GestureDetector(
                      onTap: status == 'booked'
                          ? () => cancelAppointment(item['id'].toString())
                          : () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => PatientBookingDetailsScreen(item: item)),
                              );
                              reload();
                            },
                      child: button(
                        status == 'booked' ? 'إلغاء' : 'عرض التفاصيل',
                        status == 'booked' ? Colors.red.shade50 : Colors.grey.shade100,
                        status == 'booked' ? Colors.red : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (status == 'done')
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: rated
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(rating, (i) => const Icon(Icons.star, color: Colors.orange)))
                    : Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(12)),
                        child: Column(children: [
                          const Text('قيّم تجربتك مع الطبيب'),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(5, (i) => GestureDetector(
                              onTap: () => rateAppointment(item, i + 1),
                              child: const Icon(Icons.star_border, color: Colors.orange, size: 30),
                            )),
                          ),
                        ]),
                      ),
              ),
          ],
        ),
    );
  }

  Future<void> deleteQuestion(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف السؤال'),
        content: const Text('هل تريد حذف هذا السؤال نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ApiClient.deleteQuestion(id);
    reload();
  }

  Widget questionCard(Map<String, dynamic> item) {
    final status = item['status']?.toString() ?? 'waiting';
    final answer = item['answer']?.toString() ?? '';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PatientQuestionDetailsScreen(item: item)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          children: [
            const Icon(Icons.question_answer, color: Colors.blue),
            const SizedBox(width: 8),
            Expanded(child: Text(item['title']?.toString() ?? item['question']?.toString() ?? 'سؤال طبي', style: const TextStyle(fontWeight: FontWeight.bold))),
            status == 'answered'
                ? const Icon(Icons.check_circle, color: Colors.green)
                : const Text('بانتظار الرد', style: TextStyle(color: Colors.orange)),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
              tooltip: 'حذف السؤال',
              onPressed: () => deleteQuestion(item['id'].toString()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text("التخصص: ${item['specialty'] ?? ''}", style: TextStyle(color: Colors.grey.shade600)),
        const SizedBox(height: 8),
        Text(item['description']?.toString() ?? item['text']?.toString() ?? ''),
        if (answer.isNotEmpty) ...[
          const Divider(height: 24),
          Text("تم الرد على السؤال", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
          const SizedBox(height: 6),
          Text(
            answer,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 6),
          const Text('اضغط لعرض التفاصيل كاملة', style: TextStyle(color: Colors.blue, fontSize: 12)),
        ],
      ]),
      ),
    );
  }


  Widget statusWidget(String status) {
    if (status == "done") {
      return const Row(children: [Icon(Icons.check_circle, color: Colors.green, size: 18), SizedBox(width: 4), Text("مكتمل", style: TextStyle(color: Colors.green))]);
    }
    if (status == "cancelled") {
      return const Text("تم الإلغاء", style: TextStyle(color: Colors.red));
    }
    return const Text("جاري", style: TextStyle(color: Colors.orange));
  }

  Widget serviceIcon(String type) {
    if (type == 'phone') return const Icon(Icons.phone_in_talk, color: Colors.green);
    if (type == 'home') return const Icon(Icons.home, color: Colors.deepPurple);
    return const Icon(Icons.local_hospital, color: Colors.blue);
  }

  String serviceTitle(String type) {
    if (type == 'phone') return 'مكالمة دكتور';
    if (type == 'home') return 'زيارة منزلية';
    return 'زيارة عيادة';
  }

  Widget emptyHint(String text) => Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
        ),
      );

  Widget button(String text, Color bg, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Center(
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
