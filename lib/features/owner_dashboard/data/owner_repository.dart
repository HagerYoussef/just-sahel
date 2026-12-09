import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../auth/data/auth_repository.dart';

/// Reads and updates the owner side of the API: the caller's listings, the
/// bookings guests placed on them, the wallet balance and withdrawals.
class OwnerRepository {
  OwnerRepository({http.Client? client, AuthRepository? auth})
      : _client = client ?? http.Client(),
        _auth = auth ?? AuthRepository();

  final http.Client _client;
  final AuthRepository _auth;

  static const String _host = 'https://justsahel.com';

  Future<dynamic> _send(String method, String path, {Map<String, dynamic>? body}) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to open the owner console.');
    }
    final request = http.Request(method, Uri.parse('$_host/api$path'));
    request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await _client.send(request).timeout(const Duration(seconds: 20));
    final response = await http.Response.fromStream(streamed);
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(_errorMessage(decoded) ?? 'Request failed. Please try again.');
    }
    if (decoded is Map && decoded['success'] == true) return decoded['data'];
    if (decoded is Map && decoded.containsKey('data')) return decoded['data'];
    throw const FormatException('Invalid response from the server.');
  }

  String? _errorMessage(dynamic decoded) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] is String) return error['message'] as String;
      if (error is String) return error;
      if (decoded['message'] is String) return decoded['message'] as String;
    }
    return null;
  }

  List<Map<String, dynamic>> _asList(dynamic data) {
    if (data is List) {
      return data.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
    }
    return const [];
  }

  /// Bookings guests placed on the caller's properties.
  Future<List<Map<String, dynamic>>> incomingBookings({String? status}) async {
    final query = (status == null || status.isEmpty || status == 'ALL') ? '' : '?status=$status';
    return _asList(await _send('GET', '/v1/bookings/incoming$query'));
  }

  /// Every listing the caller submitted, in any review state.
  Future<List<Map<String, dynamic>>> myProperties() async =>
      _asList(await _send('GET', '/v1/properties/mine'));

  /// The signed-in user, including the wallet balance.
  Future<Map<String, dynamic>> currentUser() async {
    final data = await _send('GET', '/v1/users/me');
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  /// The caller's own withdrawal requests.
  /// Paid stays on the owner's homes, with the gross, payout and fee totals.
  Future<Map<String, dynamic>> earnings() async {
    final data = await _send('GET', '/v1/wallet/earnings');
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  /// The owner's balance ledger, newest first, with credit and debit totals.
  Future<Map<String, dynamic>> transactions() async {
    final data = await _send('GET', '/v1/wallet/transactions');
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> myWithdrawals() async =>
      _asList(await _send('GET', '/v1/wallet/withdrawals'));

  /// APPROVED or REJECTED on a booking for one of the caller's properties.
  Future<void> setBookingStatus(String id, String status, {String? rejectionReason}) {
    final reason = rejectionReason?.trim();
    return _send(
      'PATCH',
      '/v1/bookings/${Uri.encodeComponent(id)}/status',
      body: status == 'REJECTED' && reason != null && reason.isNotEmpty
          ? {'status': status, 'rejectionReason': reason}
          : {'status': status},
    );
  }

  /// Ask for a payout. The balance is only debited once an admin approves.
  Future<void> requestWithdrawal(num amount, {String? notes}) {
    final trimmed = notes?.trim();
    return _send(
      'POST',
      '/v1/wallet/withdrawals',
      body: {
        'amount': amount,
        if (trimmed != null && trimmed.isNotEmpty) 'notes': trimmed,
      },
    );
  }

  /// Submits a new listing. The API takes multipart form data; the English
  /// text is sent as the primary translation, exactly like the web form does.
  /// Encodes a multipart body by hand. The http package's MultipartRequest
  /// stores fields in a map, so it cannot repeat a key; the API wants one
  /// `amenities` part per amenity.
  Future<(List<int>, String)> _encodeMultipart(
    List<MapEntry<String, String>> fields,
    List<MapEntry<String, String>> files,
  ) async {
    final boundary = '----justsahel${DateTime.now().microsecondsSinceEpoch}';
    final builder = BytesBuilder(copy: false);
    void write(String value) => builder.add(utf8.encode(value));
    for (final field in fields) {
      write('--$boundary\r\n');
      write('Content-Disposition: form-data; name="${field.key}"\r\n\r\n');
      write('${field.value}\r\n');
    }
    for (final file in files) {
      final bytes = await File(file.value).readAsBytes();
      final filename = file.value.split(Platform.pathSeparator).last;
      write('--$boundary\r\n');
      write('Content-Disposition: form-data; name="${file.key}"; filename="$filename"\r\n');
      write('Content-Type: application/octet-stream\r\n\r\n');
      builder.add(bytes);
      write('\r\n');
    }
    write('--$boundary--\r\n');
    return (builder.toBytes(), 'multipart/form-data; boundary=$boundary');
  }

  /// Edits an existing listing (multipart PATCH). Same fields as create; photos
  /// passed here are appended to the gallery, and leaving it empty keeps it.
  Future<String> updateProperty({
    required String id,
    required String title,
    required String description,
    required String type,
    required num bedrooms,
    required num bathrooms,
    required num maxGuests,
    required num basePrice,
    String? compound,
    String? googleMapsUrl,
    num? lat,
    num? lng,
    List<String> amenities = const [],
    List<String> photoPaths = const [],
    String? nationalIdDocPath,
    String? ownershipDocPath,
  }) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to edit a listing.');
    }
    final fields = <MapEntry<String, String>>[
      MapEntry('titleEn', title.trim()),
      MapEntry('descriptionEn', description.trim()),
      MapEntry('type', type),
      MapEntry('bedrooms', '${bedrooms.round()}'),
      MapEntry('bathrooms', '${bathrooms.round()}'),
      MapEntry('maxGuests', '${maxGuests.round()}'),
      MapEntry('basePrice', '${basePrice.round()}'),
    ];
    final compoundName = compound?.trim();
    if (compoundName != null && compoundName.isNotEmpty) {
      fields.add(MapEntry('compoundEn', compoundName));
    }
    final mapsUrl = googleMapsUrl?.trim();
    if (mapsUrl != null && mapsUrl.isNotEmpty) {
      fields.add(MapEntry('googleMapsUrl', mapsUrl));
    }
    if (lat != null) fields.add(MapEntry('lat', '$lat'));
    if (lng != null) fields.add(MapEntry('lng', '$lng'));
    for (final amenity in amenities) {
      fields.add(MapEntry('amenities', amenity));
    }
    final files = <MapEntry<String, String>>[
      for (final path in photoPaths) MapEntry('photos', path),
      if (nationalIdDocPath != null) MapEntry('nationalIdDoc', nationalIdDocPath),
      if (ownershipDocPath != null) MapEntry('ownershipDoc', ownershipDocPath),
    ];
    final (bytes, contentType) = await _encodeMultipart(fields, files);
    final request =
        http.Request('PATCH', Uri.parse('$_host/api/v1/properties/${Uri.encodeComponent(id)}'))
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Content-Type'] = contentType
          ..bodyBytes = bytes;
    final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(_errorMessage(decoded) ?? 'Could not save the listing.');
    }
    return id;
  }

  Future<String> createProperty({
    required String title,
    required String description,
    required String type,
    required num bedrooms,
    required num bathrooms,
    required num maxGuests,
    required num basePrice,
    String? compound,
    String? googleMapsUrl,
    num? lat,
    num? lng,
    List<String> amenities = const [],
    List<String> photoPaths = const [],
    String? nationalIdDocPath,
    String? ownershipDocPath,
  }) async {
    final token = await _auth.accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to list a property.');
    }
    final fields = <MapEntry<String, String>>[
      MapEntry('titleEn', title.trim()),
      MapEntry('descriptionEn', description.trim()),
      MapEntry('type', type),
      MapEntry('bedrooms', '${bedrooms.round()}'),
      MapEntry('bathrooms', '${bathrooms.round()}'),
      MapEntry('maxGuests', '${maxGuests.round()}'),
      MapEntry('basePrice', '${basePrice.round()}'),
    ];
    final compoundName = compound?.trim();
    if (compoundName != null && compoundName.isNotEmpty) {
      fields.add(MapEntry('compoundEn', compoundName));
    }
    final mapsUrl = googleMapsUrl?.trim();
    if (mapsUrl != null && mapsUrl.isNotEmpty) {
      fields.add(MapEntry('googleMapsUrl', mapsUrl));
    }
    if (lat != null) fields.add(MapEntry('lat', '$lat'));
    if (lng != null) fields.add(MapEntry('lng', '$lng'));
    for (final amenity in amenities) {
      fields.add(MapEntry('amenities', amenity));
    }
    final files = <MapEntry<String, String>>[
      for (final path in photoPaths) MapEntry('photos', path),
      if (nationalIdDocPath != null) MapEntry('nationalIdDoc', nationalIdDocPath),
      if (ownershipDocPath != null) MapEntry('ownershipDoc', ownershipDocPath),
    ];
    final (bytes, contentType) = await _encodeMultipart(fields, files);
    final request = http.Request('POST', Uri.parse('$_host/api/v1/properties'))
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Content-Type'] = contentType
      ..bodyBytes = bytes;
    final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(_errorMessage(decoded) ?? 'Could not submit the listing.');
    }
    if (decoded is Map) {
      final data = decoded['data'];
      if (data is Map) {
        final id = data['id'] ?? data['_id'];
        if (id is String) return id;
      }
    }
    return '';
  }

  Future<Map<String, num>?> resolveMapsLink(String url) async {
    final data = await _send(
      'GET',
      '/v1/properties/resolve-maps-link?url=${Uri.encodeQueryComponent(url.trim())}',
    );
    if (data is Map) {
      final lat = data['lat'];
      final lng = data['lng'];
      if (lat is num && lng is num) return {'lat': lat, 'lng': lng};
    }
    return null;
  }

  /// Archives a listing (the API keeps it, it just leaves the platform).
  Future<void> archiveProperty(String id) =>
      _send('DELETE', '/v1/properties/${Uri.encodeComponent(id)}');

  void dispose() {
    _client.close();
  }
}
