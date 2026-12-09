import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../auth/data/auth_repository.dart';
import '../../../core/network/api_failure.dart';

/// A guest review as the API returns it (the author is populated).
class PropertyReview {
  const PropertyReview({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String userName;
  final int rating;
  final String comment;
  final String createdAt;

  factory PropertyReview.fromJson(Map<String, dynamic> json) {
    final author = json['userId'];
    var name = '';
    if (author is Map) {
      name = [author['firstName'], author['lastName']]
          .whereType<String>()
          .where((part) => part.trim().isNotEmpty)
          .join(' ')
          .trim();
    }
    final id = json['id'] ?? json['_id'];
    final rating = json['rating'];
    final comment = json['comment'];
    return PropertyReview(
      id: id is String ? id : '',
      userName: name.isEmpty ? 'Guest' : name,
      rating: rating is num ? rating.round() : 0,
      comment: comment is String ? comment : '',
      createdAt: json['createdAt'] is String ? json['createdAt'] as String : '',
    );
  }
}

class ReviewsRepository {
  ReviewsRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  static const String _base = 'https://justsahel.com/api/v1/reviews';

  /// Reviews are public, so this works signed out too.
  Future<List<PropertyReview>> list(String propertyId) async {
    final response = await _client
        .get(Uri.parse('$_base?propertyId=${Uri.encodeComponent(propertyId)}'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not load reviews.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    if (data is! List) throw const FormatException('Invalid reviews response');
    return data
        .whereType<Map>()
        .map((item) => PropertyReview.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> create({
    required String propertyId,
    required int rating,
    required String comment,
  }) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to write a review.');
    }
    final response = await _client
        .post(
          Uri.parse(_base),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'propertyId': propertyId, 'rating': rating, 'comment': comment.trim()}),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Could not post your review.';
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['error'] is Map && body['error']['message'] is String) {
          message = body['error']['message'] as String;
        }
      } on FormatException {
        // Keep the default message.
      }
      throw AuthException(message);
    }
  }

  void dispose() => _client.close();
}
