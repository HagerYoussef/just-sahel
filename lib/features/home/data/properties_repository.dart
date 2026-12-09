import 'dart:convert';

import 'package:http/http.dart' as http;
import '../../../core/network/api_failure.dart';

class ApiProperty {
  const ApiProperty({
    required this.id,
    required this.title,
    required this.compound,
    required this.description,
    required this.type,
    required this.isManaged,
    required this.price,
    required this.bedrooms,
    required this.bathrooms,
    required this.maxGuests,
    required this.amenities,
    required this.photos,
  });

  final String id;
  final String title;
  final String compound;
  final String description;
  final String type;
  final bool isManaged;
  final num price;
  final int bedrooms;
  final int bathrooms;
  final int maxGuests;
  final List<String> amenities;
  final List<String> photos;

  factory ApiProperty.fromJson(Map<String, dynamic> json) {
    String localized(Object? value) =>
        value is Map && value['en'] is String ? value['en'] as String : '';

    final id = json['id'] ?? json['_id'];
    final price = json['markupPrice'];
    if (id is! String || price is! num) {
      throw const FormatException('Invalid property');
    }
    final photos = json['photos'];
    return ApiProperty(
      id: id,
      title: localized(json['title']),
      compound: localized(json['compound']),
      description: localized(json['description']),
      type: json['type'] as String? ?? '',
      isManaged: json['isManaged'] == true,
      price: price,
      bedrooms: (json['bedrooms'] as num?)?.toInt() ?? 0,
      bathrooms: (json['bathrooms'] as num?)?.toInt() ?? 0,
      maxGuests: (json['maxGuests'] as num?)?.toInt() ?? 0,
      amenities: (json['amenities'] as List? ?? []).whereType<String>().toList(),
      photos: (photos is List ? photos : [])
          .whereType<Map>()
          .map((photo) => photo['url'])
          .whereType<String>()
          .map((url) => Uri.parse('https://justsahel.com/api/').resolve(url).toString())
          .toList(),
    );
  }
}

class PropertiesPage {
  const PropertiesPage({required this.properties, required this.pages});
  final List<ApiProperty> properties;
  final int pages;
}

class PropertiesRepository {
  PropertiesRepository({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<PropertiesPage> fetch({int page = 1, int limit = 20, String? compound, Map<String, String> filters = const {}}) async {
    final uri = Uri.https('justsahel.com', '/api/v1/properties', {
      'page': '$page',
      'limit': '$limit',
      if (compound != null && compound.isNotEmpty) 'compound': compound,
      ...filters,
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw apiFailureFromResponse(response, fallback: 'Unable to load properties');
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid properties response');
    }
    final meta = body['meta'];
    return PropertiesPage(
      properties: (body['data'] as List)
          .map((item) => ApiProperty.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      pages: meta is Map && meta['pages'] is int ? meta['pages'] as int : 1,
    );
  }

  Future<List<ApiProperty>> fetchAll({String? compound, Map<String, String> filters = const {}}) async {
    final properties = <ApiProperty>[];
    var pageNumber = 1;
    int lastPage;
    do {
      final page = await fetch(page: pageNumber, limit: 100, compound: compound, filters: filters);
      properties.addAll(page.properties);
      lastPage = page.pages;
      pageNumber++;
    } while (pageNumber <= lastPage);
    return properties;
  }

  void dispose() => _client.close();
}
