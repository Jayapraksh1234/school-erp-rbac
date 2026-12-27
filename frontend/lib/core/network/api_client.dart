import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

class ApiClient {
  final TokenStorage _tokenStorage;
  final http.Client _httpClient;

  ApiClient({TokenStorage? tokenStorage, http.Client? httpClient})
      : _tokenStorage = tokenStorage ?? TokenStorage(),
        _httpClient = httpClient ?? http.Client();

  Future<Map<String, String>> _headers({bool authenticated = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated) {
      final token = await _tokenStorage.readToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? queryParams]) {
    return Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: queryParams);
  }

  Future<dynamic> get(String path, {Map<String, String>? queryParams}) async {
    try {
      final response = await _httpClient.get(
        _uri(path, queryParams),
        headers: await _headers(),
      );
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error. Please verify the API server is reachable.');
    }
  }

  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    bool authenticated = true,
  }) async {
    try {
      final response = await _httpClient.post(
        _uri(path),
        headers: await _headers(authenticated: authenticated),
        body: jsonEncode(body),
      );
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error. Please verify the API server is reachable.');
    }
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    try {
      final response = await _httpClient.patch(
        _uri(path),
        headers: await _headers(),
        body: jsonEncode(body),
      );
      return _handleResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error. Please verify the API server is reachable.');
    }
  }

  dynamic _handleResponse(http.Response response) {
    final dynamic decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String message = 'Unexpected error (${response.statusCode}).';
    if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
      message = decoded['detail'].toString();
    }
    throw ApiException(message, statusCode: response.statusCode);
  }
}
