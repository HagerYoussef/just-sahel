import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/auth/data/auth_repository.dart';
import 'package:project_2/features/owner_dashboard/data/owner_repository.dart';

class _FakeAuth extends AuthRepository {
  @override
  Future<String?> accessToken() async => 'test-token';
}

void main() {
  test('createProperty sends repeated amenities and photo parts', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response('{"data":{"id":"prop-1"}}', 201);
    });
    final repository = OwnerRepository(client: client, auth: _FakeAuth());

    final directory = await Directory.systemTemp.createTemp('js-upload');
    final photo = File('${directory.path}/cover.jpg');
    await photo.writeAsBytes([1, 2, 3, 4]);
    addTearDown(() => directory.delete(recursive: true));

    final id = await repository.createProperty(
      title: 'Dune House',
      description: 'A quiet house on the dune.',
      type: 'VILLA',
      bedrooms: 3,
      bathrooms: 2,
      maxGuests: 6,
      basePrice: 1800,
      amenities: const ['pool', 'beach'],
      photoPaths: [photo.path],
      nationalIdDocPath: photo.path,
    );

    expect(id, 'prop-1');
    expect(captured.headers['Content-Type'], contains('multipart/form-data; boundary='));
    final body = utf8.decode(captured.bodyBytes, allowMalformed: true);
    final amenityParts = RegExp('name="amenities"').allMatches(body).length;
    expect(amenityParts, 2);
    expect(body, contains('pool'));
    expect(body, contains('beach'));
    expect(body, contains('name="photos"; filename="cover.jpg"'));
    expect(body, contains('name="nationalIdDoc"; filename="cover.jpg"'));
    expect(body, contains('name="titleEn"'));
    expect(body.trimRight(), endsWith('--'));
  });

  test('createProperty reports the API error message', () async {
    final client = MockClient((request) async {
      return http.Response('{"message":"Title is required"}', 400);
    });
    final repository = OwnerRepository(client: client, auth: _FakeAuth());

    expect(
      () => repository.createProperty(
        title: '',
        description: '',
        type: 'VILLA',
        bedrooms: 1,
        bathrooms: 1,
        maxGuests: 1,
        basePrice: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
