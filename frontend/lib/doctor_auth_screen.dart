import 'package:flutter/material.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'doctor_register_screen.dart';
import 'home_screen.dart';
import 'main.dart';
import 'responsive.dart';

/// Real email/password sign-up/sign-in for doctors — replaces the phone +
/// "1234" OTP flow (otp_screen.dart / doctor_register_screen.dart's old
/// phone-based entry) for this role, mirroring patient_auth_screen.dart.
/// Sign-up creates a normal PATIENT account, same as patient_auth_screen —
/// becoming a DOCTOR only happens once an admin approves the application
/// submitted next, in doctor_register_screen.dart (see AdminService).
class DoctorAuthScreen extends StatefulWidget {
  const DoctorAuthScreen({super.key});

  @override
  State<DoctorAuthScreen> createState() => _DoctorAuthScreenState();
}

class _DoctorAuthScreenState extends State<DoctorAuthScreen> {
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
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DoctorRegisterScreen(initialName: nameController.text.trim()),
          ),
        );
        return;
      }

      await AuthService.signIn(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      if (!mounted) return;
      // Reject a non-doctor account explicitly instead of silently
      // following resolveFirebaseSignedInDestination() to the patient UI.
      final kind = await resolveSignedInAccountKind();
      if (kind != null && kind != 'DOCTOR') {
        await AuthService.signOut();
        if (!mounted) return;
        setState(() {
          error = 'هذا البريد الإلكتروني مسجَّل كحساب مريض، ولا يوجد لديك حساب طبيب به. يمكنك التسجيل كطبيب بهذا البريد أو بريد آخر.';
        });
        return;
      }
      final destination = await resolveFirebaseSignedInDestination() ?? const HomeScreen();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => destination),
        (route) => false,
      );
    } on ApiException catch (e) {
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
                  isRegistering ? 'التسجيل كطبيب' : 'تسجيل دخول الأطباء',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                if (isRegistering)
                  Text(
                    'ننشئ لك حساباً أولاً، ثم تكمل بيانات طلب الانضمام',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                const SizedBox(height: 24),
                if (isRegistering) ...[
                  _field(nameController, 'الاسم الرباعي', Icons.person),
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
                          isRegistering ? 'التالي' : 'دخول',
                          style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: loading ? null : () => setState(() => isRegistering = !isRegistering),
                  child: Text(
                    isRegistering ? 'لديك حساب؟ سجل الدخول' : 'ليس لديك حساب؟ سجل كطبيب',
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
