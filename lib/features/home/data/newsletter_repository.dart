import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../../core/network/api_failure.dart';

class NewsletterRepository {
  NewsletterRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<void> subscribe(String email, {String source = 'mobile-footer'}) async {
    final response = await _client
        .post(
          Uri.parse('https://justsahel.com/api/v1/newsletter/subscribers'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'source': source}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw apiFailureFromResponse(response, fallback: 'Newsletter subscription failed');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true) {
      throw apiFailureFromResponse(response, fallback: 'Newsletter subscription failed');
    }
  }

  void dispose() => _client.close();
}
