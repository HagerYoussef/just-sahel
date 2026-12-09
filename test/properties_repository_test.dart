import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/properties_repository.dart';

void main() {
  test('reads property data and pagination', () async {
    final repo = PropertiesRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/properties');
      expect(request.url.queryParameters['compound'], 'Marassi');
      return http.Response('''
        {"success":true,"data":[{"id":"123","title":{"en":"Villa"},
        "compound":{"en":"Marassi"},"description":{"en":"By the sea"},
        "type":"VILLA","isManaged":true,"markupPrice":18000,"bedrooms":3,"maxGuests":6,
        "amenities":["pool"],"photos":[{"url":"uploads/villa.jpg"}]}],
        "meta":{"pages":2}}
      ''', 200);
    }));
    addTearDown(repo.dispose);
    final page = await repo.fetch(compound: 'Marassi');
    expect(page.pages, 2);
    expect(page.properties.single.title, 'Villa');
    expect(page.properties.single.isManaged, isTrue);
    expect(page.properties.single.photos.single, 'https://justsahel.com/api/uploads/villa.jpg');
    expect(page.properties.single.amenities, ['pool']);
  });

  test('rejects failed responses', () async {
    final repo = PropertiesRepository(
      client: MockClient((_) async => http.Response('error', 500)),
    );
    addTearDown(repo.dispose);
    await expectLater(repo.fetch(), throwsException);
  });

  test('loads every page without dropping subsequent properties', () async {
    final repo = PropertiesRepository(client: MockClient((request) async {
      final page = int.parse(request.url.queryParameters['page']!);
      return http.Response('''
        {"success":true,"data":[{"id":"$page","markupPrice":100}],
        "meta":{"pages":2}}
      ''', 200);
    }));
    addTearDown(repo.dispose);
    final properties = await repo.fetchAll();
    expect(properties.map((property) => property.id), ['1', '2']);
  });

  test('sends supported search filters on every page', () async {
    var calls = 0;
    final repo = PropertiesRepository(client: MockClient((request) async {
      calls++;
      expect(request.url.queryParameters['type'], 'VILLA');
      expect(request.url.queryParameters['amenities'], 'pool,wifi');
      return http.Response('{"success":true,"data":[],"meta":{"pages":2}}', 200);
    }));
    addTearDown(repo.dispose);
    await repo.fetchAll(filters: {'type': 'VILLA', 'amenities': 'pool,wifi'});
    expect(calls, 2);
  });
}
