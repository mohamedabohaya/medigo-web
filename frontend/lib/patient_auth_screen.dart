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

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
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
        );
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
        return;
      }

      // Signing in to an existing account — this screen is shared by every
      // role (Firebase auth itself doesn't care), so resolve the real
      // destination from the account's actual role instead of assuming
      // PATIENT.
      await AuthService.signIn(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      if (!mounted) return;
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
