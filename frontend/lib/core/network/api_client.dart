import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../services/auth_storage.dart';
import '../config/api_config.dart';

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// REST/JSON client for the SpeechCoach backend monolith.
class ApiClient {
  ApiClient({
    required AuthStorage authStorage,
    http.Client? httpClient,
    String? baseUrl,
  })  : _authStorage = authStorage,
        _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final AuthStorage _authStorage;
  final http.Client _http;
  final String _baseUrl;

  Future<Map<String, String>> _headers({bool includeAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (ApiConfig.useNgrokSkipBrowserWarning) {
      headers['ngrok-skip-browser-warning'] = 'true';
    }
    if (includeAuth) {
      final token = await _authStorage.getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<dynamic> get(String path) async {
    final response = await _http.get(
      Uri.parse('$_baseUrl$path'),
      headers: await _headers(),
    );
    return _decodeResponse(response);
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool includeAuth = true,
  }) async {
    final response = await _http.post(
      Uri.parse('$_baseUrl$path'),
      headers: await _headers(includeAuth: includeAuth),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeResponse(response);
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) async {
    final response = await _http.patch(
      Uri.parse('$_baseUrl$path'),
      headers: await _headers(),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeResponse(response);
  }

  dynamic _decodeResponse(http.Response response) {
    final text = response.body;
    final dynamic decoded = text.isNotEmpty ? jsonDecode(text) : null;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    final detail = decoded is Map<String, dynamic>
        ? (decoded['detail']?.toString() ?? text)
        : text;
    throw ApiException(response.statusCode, detail);
  }
}
