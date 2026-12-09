import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../auth/data/auth_repository.dart';
import 'properties_repository.dart';
import '../../../core/network/api_failure.dart';

class FavoritesRepository {
  FavoritesRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  Future<void> add(String propertyId) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to save properties.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/favorites/')
        .resolve(Uri.encodeComponent(propertyId));
    final response = await _client.put(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Could not save property. Please try again.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true) {
      throw apiFailureFromResponse(response, fallback: 'Could not save property. Please try again.');
    }
  }

  Future<List<ApiProperty>> list() async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to view favourites.');
    }
    final response = await _client.get(
      Uri.parse('https://justsahel.com/api/v1/favorites'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw apiFailureFromResponse(response, fallback: 'Could not load favourites.');
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid favourites response');
    }
    final ids = (body['data'] as List).map((item) {
      if (item is! Map) throw const FormatException('Invalid favourite');
      final property = item['propertyId'];
      final id = property is String
          ? property
          : property is Map
              ? property['_id'] ?? property['id']
              : null;
      if (id is! String || id.isEmpty) throw const FormatException('Invalid favourite property');
      return id;
    }).toList();
    return Future.wait(ids.map((id) async {
      final uri = Uri.parse('https://justsahel.com/api/v1/properties/')
          .resolve(Uri.encodeComponent(id));
      final propertyResponse = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (propertyResponse.statusCode != 200) {
        throw apiFailureFromResponse(response, fallback: 'Could not load favourite property.');
      }
      final propertyBody = jsonDecode(propertyResponse.body);
      if (propertyBody is! Map || propertyBody['success'] != true || propertyBody['data'] is! Map) {
        throw const FormatException('Invalid property response');
      }
      return ApiProperty.fromJson(Map<String, dynamic>.from(propertyBody['data'] as Map));
    }));
  }

  Future<void> remove(String propertyId) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to update favourites.');
    }
    final uri = Uri.parse('https://justsahel.com/api/v1/favorites/')
        .resolve(Uri.encodeComponent(propertyId));
    final response = await _client.delete(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Could not remove favourite.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true) {
      throw apiFailureFromResponse(response, fallback: 'Could not remove favourite.');
    }
  }

  void dispose() {
    _client.close();
    _auth.dispose();
  }
}
