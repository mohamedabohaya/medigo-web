import 'dart:convert';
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
      if (serviceType != null && serviceType.isNotEmpty) 'serviceType': serviceType,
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
