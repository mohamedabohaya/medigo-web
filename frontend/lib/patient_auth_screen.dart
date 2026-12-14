import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'main.dart';
import 'navigation.dart';
import 'responsive.dart';

/// Real email/password sign-in for patients — replaces the phone + "1234"
/// OTP flow (login_screen.dart / otp_screen.dart) for this role. Doctor
/// sign-up is a separate, not-yet-migrated flow (see doctor_register_screen.dart).
class PatientAuthScreen extends StatefulWidget {
  const PatientAuthScreen({super.key});

  @override
  State<PatientAuthScreen> createState() => _PatientAuthScreenState();
}

class _PatientAuthScreenState extends State<PatientAuthScreen> {
  bool isRegistering = false;
  bool loading = false;
  String? error;

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final birthDateController = TextEditingController();
  String gender = 'MALE';

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    birthDateController.dispose();
    super.dispose();
  }

  Future<void> pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(1990),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        birthDateController.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> submit() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (isRegistering) {
        await AuthService.register(
          email: emailController.text.trim(),
          password: passwordController.text,
          name: nameController.text.trim(),
          birthDate: birthDateController.text.trim(),
          gender: gender,
        );
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
        return;
      }

      // Firebase auth itself doesn't care which form was used, so reject a
      // non-patient account explicitly instead of silently following
      // resolveFirebaseSignedInDestination() to the doctor/admin UI.
      await AuthService.signIn(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      if (!mounted) return;
      final kind = await resolveSignedInAccountKind();
      if (kind != null && kind != 'PATIENT') {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        setState(() {
          error = kind == 'DOCTOR'
              ? 'هذا البريد الإلكتروني مسجَّل كحساب طبيب، ولا يوجد لديك حساب مريض به. يمكنك إنشاء حساب مريض جديد بهذا البريد أو بريد آخر.'
              : 'لا يوجد لديك حساب مريض بهذا البريد الإلكتروني.';
        });
        return;
      }
      final destination = await resolveFirebaseSignedInDestination() ?? const MainNavigation();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => destination),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => error = AuthService.messageFor(e));
    } catch (e) {
      setState(() => error = 'تعذر الاتصال بالخادم، تأكد من تشغيله.\n$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: CenteredContent(
          maxWidth: 480,
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 40),
                Text(
                  isRegistering ? 'إنشاء حساب مريض' : 'تسجيل الدخول',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                if (isRegistering) ...[
                  _field(nameController, 'الاسم الكامل', Icons.person),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: pickBirthDate,
                    child: AbsorbPointer(
                      child: _field(birthDateController, 'تاريخ الميلاد', Icons.calendar_today),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text('الجنس', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _genderChip('MALE', 'ذكر'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _genderChip('FEMALE', 'أنثى'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                _field(emailController, 'البريد الإلكتروني', Icons.email,
                    keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 14),
                _field(passwordController, 'كلمة المرور', Icons.lock, obscure: true),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Text(error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: loading ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: loading
                      ? const SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          isRegistering ? 'إنشاء الحساب' : 'دخول',
                          style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: loading ? null : () => setState(() => isRegistering = !isRegistering),
                  child: Text(
                    isRegistering ? 'لديك حساب؟ سجل الدخول' : 'ليس لديك حساب؟ أنشئ حساباً',
                    style: const TextStyle(fontWeight: FontWeight.w600),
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

  Widget _genderChip(String value, String label) {
    final selected = gender == value;
    return GestureDetector(
      onTap: () => setState(() => gender = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.blue.shade50 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.blue : Colors.transparent),
        ),
        child: Center(
          child: Text(label, style: TextStyle(color: selected ? Colors.blue : Colors.black87, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.blue),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
