import 'api_client.dart';
import 'session_manager.dart';

/// Our own JWT-based auth (email/password) — what replaces the original
/// app's hardcoded "1234" OTP, and later Firebase Auth. The backend hashes
/// the password and issues the token; this just persists it locally (see
/// SessionManager) so the session survives a reload.
class AuthService {
  static Future<void> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? birthDate,
    String? gender,
  }) async {
    final result = await ApiClient.register(
      email: email,
      password: password,
      name: name,
      phone: phone,
      birthDate: birthDate,
      gender: gender,
    );
    await SessionManager.saveToken(result['token'] as String);
  }

  static Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final result = await ApiClient.login(email: email, password: password);
    await SessionManager.saveToken(result['token'] as String);
  }

  static Future<void> signOut() => SessionManager.clearToken();

  /// Maps an ApiException from /auth/register or /auth/login into the
  /// Arabic message the UI shows.
  static String messageFor(ApiException e) {
    if (e.statusCode == 409) return 'هذا البريد الإلكتروني مستخدم مسبقاً';
    if (e.statusCode == 401) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
    if (e.statusCode == 400) return e.friendlyMessage;
    return 'حدث خطأ غير متوقع (${e.statusCode})';
  }
}
