import 'dart:convert';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:http/http.dart' as http;
import '../../auth/data/auth_repository.dart';
import '../../../core/network/api_failure.dart';

class BookingsRepository {
  BookingsRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  Future<List<DateTimeRange>> blockedDates(String propertyId) async {
    final uri = Uri.parse('https://justsahel.com/api/v1/properties/')
        .resolve('${Uri.encodeComponent(propertyId)}/blocked-dates');
    final response = await _client.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Unable to check availability.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid availability response');
    }
    return (body['data'] as List).map((item) {
      if (item is! Map || item['start'] is! String || item['end'] is! String) {
        throw const FormatException('Invalid blocked date range');
      }
      final start = DateTime.tryParse(item['start'] as String);
      final end = DateTime.tryParse(item['end'] as String);
      if (start == null || end == null || end.isBefore(start)) {
        throw const FormatException('Invalid blocked date range');
      }
      return DateTimeRange(
        start: DateTime(start.year, start.month, start.day),
        end: DateTime(end.year, end.month, end.day),
      );
    }).toList();
  }

  Future<void> create({
    required String propertyId,
    required String guestName,
    required String guestPhone,
    required String checkIn,
    required String checkOut,
    required int guests,
  }) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to make a booking.');
    }
    final response = await _client.post(
      Uri.parse('https://justsahel.com/api/v1/bookings'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({
        'propertyId': propertyId,
        'guestName': guestName,
        'guestPhone': guestPhone,
        'checkIn': checkIn,
        'checkOut': checkOut,
        'guests': guests,
      }),
    ).timeout(const Duration(seconds: 15));
    final body = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true) {
      throw apiFailureFromResponse(
        response,
        fallback: 'Unable to submit booking. Please try again.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> mine() async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to view bookings.');
    }
    final response = await _client.get(
      Uri.parse('https://justsahel.com/api/v1/bookings/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Unable to load bookings. Please try again.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid bookings response');
    }
    return (body['data'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> eventBookings() async {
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

  Future<void> cancel(String id) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to update bookings.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/bookings/')
        .resolve('${Uri.encodeComponent(id)}/status');
    final response = await _client.patch(
      uri,
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'status': 'CANCELLED'}),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Unable to cancel this booking. Please try again.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true) {
      throw apiFailureFromResponse(response, fallback: 'Unable to cancel this booking. Please try again.');
    }
  }

  Future<Uri> paymentSession(String id) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to continue.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/bookings/')
        .resolve('${Uri.encodeComponent(id)}/payment-session');
    final response = await _client.post(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Could not start payment. Please try again.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map && body['success'] == true ? body['data'] : null;
    final url = data is Map ? data['sessionUrl'] : null;
    final parsed = url is String ? Uri.tryParse(url) : null;
    if (parsed == null || parsed.scheme != 'https' || parsed.host.isEmpty) {
      throw apiFailureFromResponse(response, fallback: 'A valid payment link was not returned.');
    }
    return parsed;
  }

  Future<Map<String, dynamic>> getById(String id) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to view this booking.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/bookings/')
        .resolve(Uri.encodeComponent(id));
    final response = await _client.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not refresh booking status.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! Map) {
      throw const FormatException('Invalid booking response');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  void dispose() {
    _client.close();
    _auth.dispose();
  }
}
