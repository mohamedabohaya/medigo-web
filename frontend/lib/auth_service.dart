import 'package:firebase_auth/firebase_auth.dart';
import 'api_client.dart';

/// Real Firebase Authentication (email/password) — what replaces the
/// original app's hardcoded "1234" OTP. Firebase handles session
/// persistence itself; this just adds the one step Firebase doesn't know
/// about: creating the matching Postgres row via the backend.
class AuthService {
  static User? get currentUser => FirebaseAuth.instance.currentUser;

  static Future<void> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? birthDate,
    String? gender,
  }) async {
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    // The new Firebase account has no Postgres row yet — this is what
    // creates it (role defaults to PATIENT on the backend).
    await ApiClient.registerUser(
      name: name,
      phone: phone,
      birthDate: birthDate,
      gender: gender,
    );
  }

  /// Creates the Firebase account only — no `/users/register` call, since
  /// that would default the new account to PATIENT. Used by the doctor
  /// sign-up flow: a doctor only gets a Postgres row once an admin
  /// approves their application (see DoctorRequestsService/AdminService).
  static Future<void> registerFirebaseOnly({
    required String email,
    required String password,
  }) async {
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  static Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  static Future<void> signOut() => FirebaseAuth.instance.signOut();

  /// Maps a FirebaseAuthException into the Arabic message the UI shows.
  static String messageFor(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'هذا البريد الإلكتروني مستخدم مسبقاً';
      case 'invalid-email':
        return 'صيغة البريد الإلكتروني غير صحيحة';
      case 'weak-password':
        return 'كلمة المرور ضعيفة جداً (6 أحرف على الأقل)';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
      default:
        return 'حدث خطأ غير متوقع (${e.code})';
    }
  }
}
