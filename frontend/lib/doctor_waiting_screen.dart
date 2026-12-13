import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'firebase_service.dart';
import 'doctor_approved_screen.dart';
import 'doctor_rejected_screen.dart';
import 'main.dart';
import 'responsive.dart';
import 'session_manager.dart';

class DoctorWaitingScreen extends StatefulWidget {
  final String? doctorId;
  const DoctorWaitingScreen({super.key, this.doctorId});

  @override
  State<DoctorWaitingScreen> createState() => _DoctorWaitingScreenState();
}

class _DoctorWaitingScreenState extends State<DoctorWaitingScreen> {
  bool loading = false;

  Future<void> logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسجيل الخروج'),
          content: const Text('هل تريد تسجيل الخروج من هذا الحساب؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('تسجيل خروج')),
          ],
        ),
      ),
    );
    if (confirm != true) return;

    await SessionManager.logoutDoctor();
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> refreshStatus() async {
    // No doctorId means we got here through the real Firebase sign-up
    // flow (doctor_auth_screen.dart / doctor_register_screen.dart), not
    // the legacy phone-based one — resolve status from the real API
    // instead of a direct Firestore read.
    if (widget.doctorId == null) {
      setState(() => loading = true);
      try {
        final destination = await resolveFirebaseSignedInDestination();
        if (!mounted) return;
        if (destination == null || destination is DoctorWaitingScreen) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('طلبك ما زال قيد المراجعة')),
          );
        } else {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => destination));
        }
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء تحديث حالة الطلب')),
        );
      } finally {
        if (mounted) setState(() => loading = false);
      }
      return;
    }

    setState(() => loading = true);
    try {
      final request = await FirebaseService.getDoctorRequestById(widget.doctorId!);
      if (!mounted) return;
      final status = request?['status']?.toString() ?? 'pending';

      final phone = request?['phone']?.toString() ?? '';
      if (status == 'approved') {
        if (phone.isNotEmpty) {
          await SessionManager.markDoctorStatusSeen(phone: phone, status: 'approved');
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DoctorApprovedScreen(doctorId: widget.doctorId, phone: phone),
          ),
        );
      } else if (status == 'rejected') {
        if (phone.isNotEmpty) {
          await SessionManager.markDoctorStatusSeen(phone: phone, status: 'rejected');
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DoctorRejectedScreen(
              reason: request?['rejectionReason']?.toString(),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('طلبك ما زال قيد المراجعة')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدث خطأ أثناء تحديث حالة الطلب')),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          backgroundColor: Colors.blue,
          centerTitle: true,
          automaticallyImplyLeading: false,
          title: const Text('انتظار الموافقة', style: TextStyle(color: Colors.white)),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'تسجيل الخروج',
              onPressed: logout,
            ),
          ],
        ),
        body: CenteredContent(
          maxWidth: 520,
          child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                child: const Icon(Icons.hourglass_top, color: Colors.blue, size: 62),
              ),
              const SizedBox(height: 24),
              const Text('طلبك قيد المراجعة', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(
                'سيتم مراجعة بياناتك ومرفقاتك خلال يوم إلى يومين. بعد القبول يمكنك الدخول إلى التطبيق.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.7, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 35),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: const Row(
                  children: [
                    Icon(Icons.verified_user, color: Colors.green),
                    SizedBox(width: 12),
                    Expanded(child: Text('سيتم تفعيل حساب الطبيب بعد موافقة الإدارة فقط.')),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: loading ? null : refreshStatus,
                  child: loading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : const Text(
                          'تحديث حالة الطلب',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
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
}
