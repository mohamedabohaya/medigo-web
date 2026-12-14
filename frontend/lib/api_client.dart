import 'dart:convert';
import 'package:http/http.dart' as http;
import 'session_manager.dart';

/// The one place in the Flutter app that calls the Node.js backend.
/// Flutter Web never talks to the Postgres database directly — every
/// business read/write goes through this API.
///
/// Base URL can be overridden at build/run time without touching code:
///   flutter run -d chrome --dart-define=API_BASE_URL=https://api.example.com
class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  /// POST /auth/register — creates the account and signs it in immediately.
  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? birthDate,
    String? gender,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (birthDate != null && birthDate.isNotEmpty) 'birthDate': birthDate,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /auth/login
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /doctors — public search with real filter/sort/pagination.
  /// Returns the raw `{items, total, page, pageSize}` the backend sends.
  static Future<Map<String, dynamic>> searchDoctors({
    String? specialty,
    String? serviceType, // clinic | home | phone
    String? sort, // price | ratingAvg
    String order = 'asc',
    String? q,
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
      if (q != null && q.isNotEmpty) 'q': q,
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

  /// PATCH /users/me — edit the signed-in user's own name/phone/birthDate/
  /// gender (any role — used today by the patient profile screen).
  static Future<Map<String, dynamic>> updateCurrentUser(
    Map<String, dynamic> data,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/users/me'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode(data),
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
    String? callType,
    String? symptoms,
    int? patientAge,
    String? patientGender, // MALE | FEMALE
    String? patientPhone,
    String? paymentAttachment,
    String? paymentAttachmentType,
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
        if (callType != null) 'callType': callType,
        if (symptoms != null) 'symptoms': symptoms,
        if (patientAge != null) 'patientAge': patientAge,
        if (patientGender != null) 'patientGender': patientGender,
        if (patientPhone != null) 'patientPhone': patientPhone,
        if (paymentAttachment != null) 'paymentAttachment': paymentAttachment,
        if (paymentAttachmentType != null)
          'paymentAttachmentType': paymentAttachmentType,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /questions — "Ask a Doctor". Any doctor of the matching
  /// specialty can later pick it up and answer (see QuestionsService on
  /// the backend).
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

  /// GET /doctors/me — the signed-in doctor's own profile.
  static Future<Map<String, dynamic>> getOwnDoctorProfile() async {
    final response = await http.get(
      Uri.parse('$baseUrl/doctors/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /appointments/me — the signed-in patient's own bookings. `status`
  /// is a real server-side filter (requirement 8), not a client-side one.
  static Future<List<Map<String, dynamic>>> listMyAppointmentsAsPatient({
    int pageSize = 50,
    String? status,
  }) async {
    final uri = Uri.parse('$baseUrl/appointments/me').replace(
      queryParameters: {
        'pageSize': '$pageSize',
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final response = await http.get(uri, headers: await _authHeaders());
    _checkOk(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return (body['items'] as List).cast<Map<String, dynamic>>();
  }

  /// POST /ratings — the patient rating a DONE appointment's doctor.
  static Future<void> rateAppointment({
    required String appointmentId,
    required int score,
    String? comment,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/ratings'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({
        'appointmentId': appointmentId,
        'score': score,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      }),
    );
    _checkOk(response);
  }

  /// GET /ratings — a doctor's public reviews, paginated (requirement 8).
  static Future<Map<String, dynamic>> listRatings({
    required String doctorId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse('$baseUrl/ratings').replace(queryParameters: {
      'doctorId': doctorId,
      'page': '$page',
      'pageSize': '$pageSize',
    });
    final response = await http.get(uri);
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// DELETE /ratings/:id — admin-only removal of an inappropriate review.
  static Future<void> deleteRating(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/ratings/$id'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// GET /appointments/doctor/me — the signed-in doctor's own bookings.
  /// `status` is a real server-side filter (requirement 8).
  static Future<List<Map<String, dynamic>>> listMyAppointmentsAsDoctor({
    int pageSize = 50,
    String? status,
  }) async {
    final uri = Uri.parse('$baseUrl/appointments/doctor/me').replace(
      queryParameters: {
        'pageSize': '$pageSize',
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final response = await http.get(uri, headers: await _authHeaders());
    _checkOk(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return (body['items'] as List).cast<Map<String, dynamic>>();
  }

  /// DELETE /appointments/:id — admin-only hard delete.
  static Future<void> deleteAppointment(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/appointments/$id'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// PATCH /appointments/:id/done — doctor marks a visit complete.
  static Future<void> markAppointmentDone(String id) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/appointments/$id/done'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// PATCH /appointments/:id/cancel — either the patient or the treating
  /// doctor may call this; the backend checks ownership against whichever
  /// role the signed-in user actually has.
  static Future<void> cancelAppointment(String id) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/appointments/$id/cancel'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// GET /questions/doctor/me — questions matching the signed-in doctor's
  /// specialty; any doctor of that specialty can see and answer them.
  /// `status` is a real server-side filter (requirement 8).
  static Future<List<Map<String, dynamic>>> getDoctorQuestions({
    String? status,
  }) async {
    final uri = Uri.parse('$baseUrl/questions/doctor/me').replace(
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final response = await http.get(uri, headers: await _authHeaders());
    _checkOk(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return (body['items'] as List).cast<Map<String, dynamic>>();
  }

  /// POST /questions/:id/answer
  static Future<void> answerQuestion(String id, String answer) async {
    final response = await http.post(
      Uri.parse('$baseUrl/questions/$id/answer'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({'answer': answer}),
    );
    _checkOk(response);
  }

  /// DELETE /questions/:id — the asking patient withdrawing their own
  /// question.
  static Future<void> deleteQuestion(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/questions/$id'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// GET /questions/doctor/:doctorId/answered — public, shown on a
  /// doctor's own profile page to any visitor (doctor_details_screen.dart).
  static Future<List<Map<String, dynamic>>> getAnsweredQuestionsForDoctor(
    String doctorId,
  ) async {
    final response = await http.get(
      Uri.parse('$baseUrl/questions/doctor/$doctorId/answered'),
    );
    _checkOk(response);
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  /// GET /dashboard/doctor/me — real aggregate indicators, not a static list.
  static Future<Map<String, dynamic>> getDoctorDashboard() async {
    final response = await http.get(
      Uri.parse('$baseUrl/dashboard/doctor/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /dashboard/admin — real aggregate indicators for the admin UI.
  static Future<Map<String, dynamic>> getAdminDashboard() async {
    final response = await http.get(
      Uri.parse('$baseUrl/dashboard/admin'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /admin/doctor-requests — real search/filter/sort/pagination
  /// (requirement 8), not a hardcoded top-50 of only pending requests.
  /// Returns the raw `{items, total, page, pageSize}` the backend sends.
  static Future<Map<String, dynamic>> listDoctorRequests({
    String status = 'pending',
    String? q,
    String sort = 'createdAt',
    String order = 'desc',
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse('$baseUrl/admin/doctor-requests').replace(
      queryParameters: {
        'status': status,
        'sort': sort,
        'order': order,
        'page': '$page',
        'pageSize': '$pageSize',
        if (q != null && q.isNotEmpty) 'q': q,
      },
    );
    final response = await http.get(uri, headers: await _authHeaders());
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// DELETE /admin/doctor-requests/:id — removes the application record
  /// entirely (distinct from reject, which keeps it marked rejected).
  static Future<void> deleteDoctorRequest(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/admin/doctor-requests/$id'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// GET /admin/users — real search/filter/sort/pagination (requirement 8).
  static Future<Map<String, dynamic>> listAdminUsers({
    String? role, // PATIENT | DOCTOR | ADMIN
    String? q,
    String sort = 'createdAt',
    String order = 'desc',
    int page = 1,
    int pageSize = 20,
  }) async {
    final uri = Uri.parse('$baseUrl/admin/users').replace(
      queryParameters: {
        'sort': sort,
        'order': order,
        'page': '$page',
        'pageSize': '$pageSize',
        if (role != null && role.isNotEmpty) 'role': role,
        if (q != null && q.isNotEmpty) 'q': q,
      },
    );
    final response = await http.get(uri, headers: await _authHeaders());
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// DELETE /admin/users/:id — admin removing an account. The backend
  /// refuses (409) when the account has real history attached.
  static Future<void> deleteAdminUser(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/admin/users/$id'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// DELETE /users/me — a real self-service account deletion.
  static Future<void> deleteMyAccount() async {
    final response = await http.delete(
      Uri.parse('$baseUrl/users/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
  }

  /// POST /admin/doctor-requests/bulk-approve — the spec's required bulk
  /// operation: one call approves many pending applications at once.
  static Future<Map<String, dynamic>> bulkApproveDoctorRequests(
    List<String> requestIds,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/admin/doctor-requests/bulk-approve'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({'requestIds': requestIds}),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /admin/doctor-requests/bulk-reject
  static Future<Map<String, dynamic>> bulkRejectDoctorRequests(
    List<String> requestIds, {
    String? reason,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/admin/doctor-requests/bulk-reject'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({
        'requestIds': requestIds,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// POST /doctor-requests — submits a real doctor application tied to the
  /// signed-in account. Becoming a DOCTOR only happens once an admin
  /// bulk-approves it (see AdminService).
  static Future<Map<String, dynamic>> submitDoctorRequest({
    required String name,
    required String specialty,
    String? nationalId,
    String? birthDate,
    String? gender,
    String? university,
    String? graduationYear,
    String? licenseNo,
    String? experienceYears,
    String? currentWork,
    String? personalPhoto,
    String? nationalIdPhoto,
    String? graduationCertificate,
    String? licensePhoto,
    String? experienceCertificate,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/doctor-requests'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode({
        'name': name,
        'specialty': specialty,
        if (nationalId != null && nationalId.isNotEmpty) 'nationalId': nationalId,
        if (birthDate != null && birthDate.isNotEmpty) 'birthDate': birthDate,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        if (university != null && university.isNotEmpty) 'university': university,
        if (graduationYear != null && graduationYear.isNotEmpty) 'graduationYear': graduationYear,
        if (licenseNo != null && licenseNo.isNotEmpty) 'licenseNo': licenseNo,
        if (experienceYears != null && experienceYears.isNotEmpty) 'experienceYears': experienceYears,
        if (currentWork != null && currentWork.isNotEmpty) 'currentWork': currentWork,
        if (personalPhoto != null) 'personalPhoto': personalPhoto,
        if (nationalIdPhoto != null) 'nationalIdPhoto': nationalIdPhoto,
        if (graduationCertificate != null) 'graduationCertificate': graduationCertificate,
        if (licensePhoto != null) 'licensePhoto': licensePhoto,
        if (experienceCertificate != null) 'experienceCertificate': experienceCertificate,
      }),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// GET /doctor-requests/me — the signed-in account's own latest doctor
  /// application (pending/approved/rejected), or null if it never
  /// submitted one.
  static Future<Map<String, dynamic>?> getMyDoctorRequestStatus() async {
    final response = await http.get(
      Uri.parse('$baseUrl/doctor-requests/me'),
      headers: await _authHeaders(),
    );
    _checkOk(response);
    final body = jsonDecode(response.body);
    return body == null ? null : body as Map<String, dynamic>;
  }

  /// POST /doctors/me — create the signed-in doctor's own profile, once,
  /// right after admin approval.
  static Future<Map<String, dynamic>> createOwnDoctorProfile(
    Map<String, dynamic> data,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/doctors/me'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode(data),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// PATCH /doctors/me — update the signed-in doctor's own profile.
  static Future<Map<String, dynamic>> updateOwnDoctorProfile(
    Map<String, dynamic> data,
  ) async {
    final response = await http.patch(
      Uri.parse('$baseUrl/doctors/me'),
      headers: await _authHeaders(contentType: true),
      body: jsonEncode(data),
    );
    _checkOk(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  static Future<Map<String, String>> _authHeaders(
      {bool contentType = false}) async {
    final token = await SessionManager.getToken();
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

  /// The backend's validation-error text (NestJS's ValidationPipe returns
  /// `{"message": ["field must be ..."]}` or a single string), joined into
  /// one readable line — falls back to the raw body if it isn't JSON shaped
  /// that way. Lets callers show the actual per-field reason instead of a
  /// generic "something went wrong".
  String get friendlyMessage {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['message'] != null) {
        final message = decoded['message'];
        if (message is List) return message.join('\n');
        return message.toString();
      }
    } catch (_) {
      // Not JSON, or not shaped like a Nest error response.
    }
    return body;
  }

  @override
  String toString() => 'ApiException($statusCode): $body';
}
