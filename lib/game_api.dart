import 'dart:convert';

import 'package:http/http.dart' as http;

/// Client for the development API. The caller manages the guest token.
class GameApi {
  GameApi(this.baseUrl, {http.Client? client})
    : _client = client ?? http.Client();

  final Uri baseUrl;
  final http.Client _client;
  String? token;

  Future<Map<String, dynamic>> request(String method, String path) async {
    final uri = baseUrl.resolve(path);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final response = method == 'GET'
        ? await _client.get(uri, headers: headers)
        : await _client.post(uri, headers: headers, body: '{}');
    final result =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GameApiException(
        response.statusCode,
        result['error'] as String? ?? '요청 실패',
      );
    }
    return result;
  }

  Future<void> createGuest() async {
    final result = await request('POST', '/v1/players');
    token = result['token'] as String;
  }

  Future<Map<String, dynamic>> profile() => request('GET', '/v1/me');
  Future<Map<String, dynamic>> stages() => request('GET', '/v1/stages');
  Future<Map<String, dynamic>> maps() => request('GET', '/v1/maps');
  Future<Map<String, dynamic>> map(String id) =>
      request('GET', '/v1/maps/${Uri.encodeComponent(id)}');
  Future<Map<String, dynamic>> towers() => request('GET', '/v1/towers');
  Future<Map<String, dynamic>> startAttempt() =>
      request('POST', '/v1/attempts');
  Future<Map<String, dynamic>> failAttempt(String id) =>
      request('POST', '/v1/attempts/${Uri.encodeComponent(id)}/fail');

  void close() => _client.close();
}

class GameApiException implements Exception {
  GameApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;
}
