import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../auth/data/auth_repository.dart';
import '../../../core/network/api_failure.dart';

class EventsRepository {
  EventsRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();
  final http.Client _client;
  final AuthRepository _auth;

  Future<Map<String, dynamic>> book(String eventId, int tickets) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to book tickets.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/events/')
        .resolve('${Uri.encodeComponent(eventId)}/bookings');
    final response = await _client.post(
      uri,
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'tickets': tickets}),
    ).timeout(const Duration(seconds: 15));
    final body = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true || body['data'] is! Map) {
      throw apiFailureFromResponse(response, fallback: 'Unable to book tickets. Please check your bookings before retrying.');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> myBookings() async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to view tickets.');
    }
    final response = await _client.get(
      Uri.parse('https://justsahel.com/api/v1/events/bookings/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw apiFailureFromResponse(response, fallback: 'Unable to load tickets.');
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid event bookings response');
    }
    return (body['data'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchAll() async {
    final events = <Map<String, dynamic>>[];
    var page = 1;
    var pages = 1;
    do {
      final response = await _client.get(Uri.https('justsahel.com', '/api/v1/events', {
        'page': '$page',
        'limit': '100',
      })).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw apiFailureFromResponse(response, fallback: 'Unable to load events');
      final body = jsonDecode(response.body);
      if (body is! Map || body['success'] != true || body['data'] is! List) {
        throw const FormatException('Invalid events response');
      }
      events.addAll((body['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
      final meta = body['meta'];
      pages = meta is Map && meta['pages'] is int ? meta['pages'] as int : 1;
      page++;
    } while (page <= pages);
    return events;
  }

  void dispose() {
    _client.close();
    _auth.dispose();
  }
}
