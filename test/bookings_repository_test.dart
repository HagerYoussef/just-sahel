import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/auth/data/auth_repository.dart';
import 'package:project_2/features/home/data/bookings_repository.dart';
import 'package:project_2/core/network/api_failure.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads bookings using the saved session', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/bookings/mine');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":[{"status":"PENDING"}]}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.mine()).single['status'], 'PENDING');
  });

  test('requires a session', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final repo = BookingsRepository(client: MockClient((_) async {
      fail('No request should be sent without a token');
    }));
    addTearDown(repo.dispose);
    await expectLater(repo.mine(), throwsA(isA<AuthException>()));
  });

  test('sends a cancellation to the documented status endpoint', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/bookings/booking123/status');
      expect(request.body, '{"status":"CANCELLED"}');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":{}}', 200);
    }));
    addTearDown(repo.dispose);
    await repo.cancel('booking123');
  });

  test('submits a booking with the documented fields', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/bookings');
      expect(request.headers['Authorization'], 'Bearer token');
      expect(request.body, '{"propertyId":"p1","guestName":"Mona Ali","guestPhone":"+201234567890","checkIn":"2026-08-10","checkOut":"2026-08-12","guests":2}');
      return http.Response('{"success":true,"data":{}}', 201);
    }));
    addTearDown(repo.dispose);
    await repo.create(propertyId: 'p1', guestName: 'Mona Ali', guestPhone: '+201234567890', checkIn: '2026-08-10', checkOut: '2026-08-12', guests: 2);
  });

  test('loads public blocked dates for a property', () async {
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/properties/p1/blocked-dates');
      return http.Response('{"success":true,"data":[{"start":"2026-08-10","end":"2026-08-12"}]}', 200);
    }));
    addTearDown(repo.dispose);
    final ranges = await repo.blockedDates('p1');
    expect(ranges.single.start, DateTime(2026, 8, 10));
    expect(ranges.single.end, DateTime(2026, 8, 12));
  });

  test('loads event tickets using the signed-in session', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/events/bookings/mine');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":[{"status":"PAID"}]}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.eventBookings()).single['status'], 'PAID');
  });

  test('accepts only a secure payment session URL', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/bookings/b1/payment-session');
      return http.Response('{"success":true,"data":{"sessionUrl":"https://pay.example.com/session"}}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.paymentSession('b1')).scheme, 'https');
  });

  test('rejects insecure payment links', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((_) async =>
        http.Response('{"success":true,"data":{"sessionUrl":"http://pay.example.com"}}', 200)));
    addTearDown(repo.dispose);
    await expectLater(repo.paymentSession('b1'), throwsA(isA<ApiException>()));
  });

  test('retrieves the authoritative booking status', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = BookingsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/bookings/b1');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":{"id":"b1","status":"PAID"}}', 200);
    }));
    addTearDown(repo.dispose);
    expect((await repo.getById('b1'))['status'], 'PAID');
  });
}
