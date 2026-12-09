import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/auth/data/auth_repository.dart';
import 'package:project_2/features/home/data/favorites_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saves a property using the signed-in session', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = FavoritesRepository(client: MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/favorites/abc123');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":{}}', 200);
    }));
    addTearDown(repo.dispose);
    await repo.add('abc123');
  });

  test('requires a session before saving', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final repo = FavoritesRepository(client: MockClient((_) async {
      fail('No request should be made without a session');
    }));
    addTearDown(repo.dispose);
    await expectLater(repo.add('abc123'), throwsA(isA<AuthException>()));
  });

  test('loads and removes saved properties', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = FavoritesRepository(client: MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/v1/properties/abc123') {
        return http.Response('{"success":true,"data":{"id":"abc123","markupPrice":200,"title":{"en":"Villa"}}}', 200);
      }
      expect(request.headers['Authorization'], 'Bearer token');
      if (request.method == 'GET') {
        return http.Response('{"success":true,"data":[{"propertyId":"abc123"}]}', 200);
      }
      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/v1/favorites/abc123');
      return http.Response('{"success":true,"data":{}}', 200);
    }));
    addTearDown(repo.dispose);
    final items = await repo.list();
    expect(items.single.title, 'Villa');
    await repo.remove(items.single.id);
  });
}
