import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../../core/network/api_failure.dart';

class Compound {
  const Compound({required this.name, required this.propertyCount});

  final String name;
  final int propertyCount;

  factory Compound.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final count = json['propertyCount'];
    if (name is! Map || name['en'] is! String || count is! int) {
      throw const FormatException('Invalid compound');
    }
    return Compound(name: name['en'] as String, propertyCount: count);
  }
}

class CompoundsRepository {
  CompoundsRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<Compound>> fetch() async {
    final response = await _client
        .get(Uri.parse('https://justsahel.com/api/v1/compounds'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw apiFailureFromResponse(response, fallback: 'Unable to load compounds');
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid compounds response');
    }
    return (body['data'] as List)
        .map((item) => Compound.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  void dispose() => _client.close();
}
