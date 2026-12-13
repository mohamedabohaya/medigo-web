import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// The one place in the Flutter app that calls the Node.js backend.
/// Per the proposed architecture, Flutter Web never talks to Firestore or
/// PostgreSQL directly — every business read/write goes through this API.
///
/// Base URL can be overridden at build/run time without touching code:
///   flutter run -d chrome --dart-define=API_BASE_URL=https://api.example.com
class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  /// GET /doctors — public search with real filter/sort/pagination.
  /// Returns the raw `{items, total, page, pageSize}` the backend sends.
  static Future<Map<String, dynamic>> searchDoctors({
    String? specialty,
    String? serviceType, // clinic | home | phone
    String? sort, // price | ratingAvg
    String order = 'asc',
    int page = 1,
    int pageSize = 50,
  }) async {
    final params = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
      'order': order,
      if (specialty != null && specialty.isNotEmpty) 'specialty': specialty,
      if (serviceType != null && serviceType.isNotEmpty)
        'serviceType': serviceType,
      if (sort != null && sort.isNotEmpty) 'sort': sort,
    };
    final uri = Uri.parse('$baseUrl/doctors').replace(queryParameters: params);
    final response = await http.get(uri);
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /doctors/:id
  static Future<Map<String, dynamic>> getDoctorById(String id) async {
    final response = await http.get(Uri.parse('$baseUrl/doctors/$id'));
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /users/register — called once, right after Firebase sign-up,
  /// with the fresh ID token. Safe to call again (idempotent server-side).
  static Future<Map<String, dynamic>> registerUser({
    required String name,
    String? phone,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users/register'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({'name': name, if (phone != null) 'phone': phone}),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /users/me — the signed-in user's own Postgres row (id, role, ...).
  static Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /appointments — books a visit and, in the same write, computes
  /// and stores the fee Transaction (see AppointmentsService on the
  /// backend). Requires a signed-in PATIENT.
  static Future<Map<String, dynamic>> bookAppointment({
    required String doctorId,
    required String serviceType, // CLINIC_VISIT | HOME_VISIT | PHONE_CONSULT
    required DateTime scheduledAt,
    String? addressCity,
    String? addressArea,
    String? addressStreet,
    String? addressBuilding,
    String? addressFloor,
    String? addressApartment,
    String? addressLandmark,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/appointments'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({
        'doctorId': doctorId,
        'serviceType': serviceType,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        if (addressCity != null) 'addressCity': addressCity,
        if (addressArea != null) 'addressArea': addressArea,
        if (addressStreet != null) 'addressStreet': addressStreet,
        if (addressBuilding != null) 'addressBuilding': addressBuilding,
        if (addressFloor != null) 'addressFloor': addressFloor,
        if (addressApartment != null) 'addressApartment': addressApartment,
        if (addressLandmark != null) 'addressLandmark': addressLandmark,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /questions — "Ask a Doctor". Any doctor of the matching
  /// specialty can later pick it up and answer (see QuestionsService on
  /// the backend); it lives in Firestore, not Postgres — a one-off,
  /// variable-shape thread, not relational business data.
  static Future<Map<String, dynamic>> askQuestion({
    required String specialty,
    required String title,
    required String description,
    String? age,
    String? gender,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/questions'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({
        'specialty': specialty,
        'title': title,
        'description': description,
        if (age != null) 'age': age,
        if (gender != null) 'gender': gender,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /questions/me — the signed-in patient's own questions, newest first.
  static Future<List<Map<String, dynamic>>> getMyQuestions() async {
    final response = await http.get(
      Uri.parse('$baseUrl/questions/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, String>> _authHeaders(
      {bool contentType = false}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      if (token != null) 'Authorization': 'Bearer $token',
      if (contentType) 'Content-Type': 'application/json',
    };
  }

  static void _checkOk(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, response.body);
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String body;
  ApiException(this.statusCode, this.body);

  @override
  String toString() => 'ApiException($statusCode): $body';
}
