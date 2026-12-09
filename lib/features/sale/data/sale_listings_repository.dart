import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../auth/data/auth_repository.dart';

/// A home for sale, as the public listing routes return it.
class SaleListing {
  const SaleListing({
    required this.id,
    required this.title,
    required this.compound,
    required this.type,
    required this.price,
    required this.priceOnRequest,
    required this.areaM2,
    required this.bedrooms,
    required this.bathrooms,
    required this.finishing,
    required this.market,
    required this.status,
    required this.coverUrl,
    required this.description,
    required this.photos,
  });

  final String id;
  final String title;
  final String compound;
  final String type;
  final num? price;
  final bool priceOnRequest;
  final num areaM2;
  final int bedrooms;
  final int bathrooms;
  final String finishing;
  final String market;
  final String status;
  final String coverUrl;
  final String description;
  final List<String> photos;

  static String _text(Object? value) {
    if (value is Map && value['en'] is String) return value['en'] as String;
    if (value is String) return value;
    return '';
  }

  static String _photo(Object? value) {
    if (value is! String || value.isEmpty) return '';
    return Uri.parse('https://justsahel.com/api/').resolve(value).toString();
  }

  factory SaleListing.fromJson(Map<String, dynamic> json) {
    final id = json['id'] ?? json['_id'];
    final price = json['price'];
    final photos = json['photos'];
    final ordered = (photos is List ? photos : [])
        .whereType<Map>()
        .toList()
      ..sort((a, b) => ((a['order'] as num?) ?? 0).compareTo((b['order'] as num?) ?? 0));
    return SaleListing(
      id: id is String ? id : '',
      title: _text(json['title']),
      compound: _text(json['compound']),
      type: json['type'] is String ? json['type'] as String : '',
      price: price is num ? price : null,
      priceOnRequest: json['priceOnRequest'] == true || price is! num,
      areaM2: (json['areaM2'] as num?) ?? 0,
      bedrooms: (json['bedrooms'] as num?)?.toInt() ?? 0,
      bathrooms: (json['bathrooms'] as num?)?.toInt() ?? 0,
      finishing: json['finishing'] is String ? json['finishing'] as String : '',
      market: json['market'] is String ? json['market'] as String : '',
      status: json['status'] is String ? json['status'] as String : '',
      coverUrl: _photo(json['coverUrl'] ?? (ordered.isNotEmpty ? ordered.first['url'] : null)),
      description: _text(json['description']),
      photos: ordered.map((photo) => _photo(photo['url'])).where((url) => url.isNotEmpty).toList(),
    );
  }
}

class SaleListingsRepository {
  SaleListingsRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  static const String _base = 'https://justsahel.com/api/v1/sale-listings';

  /// The public listing page, with the same filters the website sends:
  /// search text, type, sort and a price range, a page at a time.
  Future<List<SaleListing>> list({
    int page = 1,
    int limit = 12,
    String query = '',
    List<String> types = const [],
    String sort = 'newest',
    int? priceMin,
    int? priceMax,
  }) async {
    final params = <String, String>{'page': '$page', 'limit': '$limit'};
    final trimmed = query.trim();
    if (trimmed.isNotEmpty) params['q'] = trimmed;
    if (types.isNotEmpty) params['type'] = types.join(',');
    if (sort.isNotEmpty) params['sort'] = sort;
    if (priceMin != null) params['priceMin'] = '$priceMin';
    if (priceMax != null) params['priceMax'] = '$priceMax';
    final uri = Uri.parse(_base).replace(queryParameters: params);
    final response = await _client.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not load homes for sale.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    if (data is! List) throw const FormatException('Invalid sale listings response');
    return data
        .whereType<Map>()
        .map((item) => SaleListing.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// The signed-in seller's own listings, with their review status.
  Future<List<SaleListing>> mine() async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to see your listings.');
    }
    final response = await _client
        .get(Uri.parse('$_base/mine'), headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not load your sale listings.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    if (data is! List) throw const FormatException('Invalid sale listings response');
    return data
        .whereType<Map>()
        .map((item) => SaleListing.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Views and leads for the seller's listings, as the web dashboard shows them.
  Future<Map<String, dynamic>> myStats() async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to see your listing stats.');
    }
    final response = await _client
        .get(Uri.parse('$_base/mine/stats'), headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not load your listing stats.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<SaleListing> detail(String id) async {
    final response = await _client
        .get(Uri.parse('$_base/${Uri.encodeComponent(id)}'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw apiFailureFromResponse(response, fallback: 'Could not load this home.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    if (data is! Map) throw const FormatException('Invalid sale listing response');
    return SaleListing.fromJson(Map<String, dynamic>.from(data));
  }

  /// Publishes a sale listing as the signed-in owner. Photos go up as repeated
  /// `photos` parts, the same shape the web sends.
  Future<String> create({
    required String title,
    required String description,
    required String type,
    required String market,
    required String finishing,
    required String deliveryStatus,
    required String paymentMethod,
    required num areaM2,
    required num bedrooms,
    required num bathrooms,
    required bool priceOnRequest,
    num? price,
    num? gardenAreaM2,
    String? compound,
    String? deliveryDate,
    num? downPaymentPercent,
    num? installmentYears,
    String? googleMapsUrl,
    List<String> photoPaths = const [],
  }) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to publish a listing.');
    }
    final request = http.MultipartRequest('POST', Uri.parse(_base))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['titleEn'] = title.trim()
      ..fields['descriptionEn'] = description.trim()
      ..fields['type'] = type
      ..fields['market'] = market
      ..fields['finishing'] = finishing
      ..fields['deliveryStatus'] = deliveryStatus
      ..fields['paymentMethod'] = paymentMethod
      ..fields['priceOnRequest'] = '$priceOnRequest'
      ..fields['areaM2'] = '${areaM2.round()}'
      ..fields['bedrooms'] = '${bedrooms.round()}'
      ..fields['bathrooms'] = '${bathrooms.round()}';
    if (!priceOnRequest && price != null) request.fields['price'] = '${price.round()}';
    if (gardenAreaM2 != null) request.fields['gardenAreaM2'] = '${gardenAreaM2.round()}';
    final compoundName = compound?.trim();
    if (compoundName != null && compoundName.isNotEmpty) {
      request.fields['compoundEn'] = compoundName;
    }
    if (deliveryStatus != 'READY' && deliveryDate != null && deliveryDate.trim().isNotEmpty) {
      request.fields['deliveryDate'] = deliveryDate.trim();
    }
    if (paymentMethod != 'CASH') {
      if (downPaymentPercent != null) {
        request.fields['downPaymentPercent'] = '${downPaymentPercent.round()}';
      }
      if (installmentYears != null) {
        request.fields['installmentYears'] = '${installmentYears.round()}';
      }
    }
    final mapsUrl = googleMapsUrl?.trim();
    if (mapsUrl != null && mapsUrl.isNotEmpty) request.fields['googleMapsUrl'] = mapsUrl;
    for (final path in photoPaths) {
      request.files.add(await http.MultipartFile.fromPath('photos', path));
    }
    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        response.body.isEmpty ? 'Could not publish the listing.' : 'Could not publish the listing.',
      );
    }
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    if (data is Map) {
      final id = data['id'] ?? data['_id'];
      if (id is String) return id;
    }
    return '';
  }

  /// Registers a buyer's interest in one listing, the same call the web's
  /// enquiry form makes. Public: no account needed.
  Future<void> registerInterest({
    required String listingId,
    required String name,
    required String phone,
    required String email,
    String? message,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'locale': 'en',
      'consent': true,
    };
    final note = message?.trim();
    if (note != null && note.isNotEmpty) body['message'] = note;
    final response = await _client
        .post(
          Uri.parse('$_base/${Uri.encodeComponent(listingId)}/leads'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const FormatException('Could not send your enquiry.');
    }
  }

  void dispose() => _client.close();
}
