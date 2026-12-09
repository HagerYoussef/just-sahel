import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../auth/data/auth_repository.dart';
import '../../../core/network/api_failure.dart';

class ChatRepository {
  ChatRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  Future<dynamic> _request(String method, String path, {Map<String, dynamic>? body}) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to use chat.');
    }
    final request = http.Request(method, Uri.parse('https://justsahel.com/api$path'));
    request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await _client.send(request).timeout(const Duration(seconds: 15));
    final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Chat request failed. Please try again.');
    }
    final data = jsonDecode(response.body);
    if (data is! Map || data['success'] != true) throw const FormatException('Invalid chat response');
    return data['data'];
  }

  /// Which of these people the API reports as online right now.
  ///
  /// GET /chats/presence answers with ids only - there is no last-seen field in
  /// the data, so nothing here invents one. The website keeps this live over a
  /// socket; the app reads it when a thread is opened.
  Future<Set<String>> presence(List<String> userIds) async {
    final unique = userIds.where((id) => id.isNotEmpty).toSet().toList();
    final online = <String>{};
    for (var start = 0; start < unique.length; start += 50) {
      final batch = unique.skip(start).take(50).join(',');
      final data = await _request(
        'GET',
        '/v1/chats/presence?userIds=${Uri.encodeQueryComponent(batch)}',
      );
      if (data is Map && data['online'] is List) {
        online.addAll((data['online'] as List).whereType<String>());
      }
    }
    return online;
  }

  Future<dynamic> conversations() => _request('GET', '/v1/chats');
  Future<dynamic> messages(String id) =>
      _request('GET', '/v1/chats/${Uri.encodeComponent(id)}/messages?limit=30');
  Future<dynamic> send(String id, String content) =>
      _request('POST', '/v1/chats/${Uri.encodeComponent(id)}/messages', body: {'content': content});
  Future<dynamic> markRead(String id) =>
      _request('PATCH', '/v1/chats/${Uri.encodeComponent(id)}/read');
  Future<String> start(String propertyId) async {
    final data = await _request('POST', '/v1/chats', body: {'propertyId': propertyId});
    if (data is! Map || data['_id'] is! String || (data['_id'] as String).isEmpty) {
      throw const FormatException('Invalid conversation response');
    }
    return data['_id'] as String;
  }

  void dispose() {
    _client.close();
    _auth.dispose();
  }
}
