import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/events_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fetches all pages of upcoming events', () async {
    var calls = 0;
    final repo = EventsRepository(client: MockClient((request) async {
      calls++;
      expect(request.url.path, '/api/v1/events');
      final page = request.url.queryParameters['page'];
      return http.Response('{"success":true,"data":[{"id":"$page"}],"meta":{"pages":2}}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.fetchAll()).map((event) => event['id']), ['1', '2']);
    expect(calls, 2);
  });

  test('reports an API failure', () async {
    final repo = EventsRepository(client: MockClient((_) async => http.Response('error', 500)));
    addTearDown(repo.dispose);
    await expectLater(repo.fetchAll(), throwsException);
  });

  test('submits a ticket request for a signed-in user', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = EventsRepository(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/events/event1/bookings');
      expect(request.headers['Authorization'], 'Bearer token');
      expect(request.body, '{"tickets":2}');
      return http.Response('{"success":true,"data":{"bookingId":"b1","sessionUrl":"https://pay.example.com/session"}}', 201);
    }));
    addTearDown(repo.dispose);
    expect((await repo.book('event1', 2))['bookingId'], 'b1');
  });

  test('retrieves event booking status', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = EventsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/events/bookings/mine');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":[{"_id":"b1","status":"PAID"}]}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.myBookings()).single['status'], 'PAID');
  });
}
