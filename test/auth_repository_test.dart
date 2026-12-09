import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/auth/data/auth_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('saves the access token after a successful login', () async {
    final auth = AuthRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/auth/login');
      expect(jsonDecode(request.body), {'email': 'a@example.com', 'password': 'secret'});
      return http.Response('{"success":true,"data":{"accessToken":"token"}}', 200);
    }));
    addTearDown(auth.dispose);
    await auth.login('a@example.com', 'secret');
    expect(await auth.accessToken(), 'token');
    await auth.logout();
    expect(await auth.accessToken(), isNull);
  });

  test('does not save a token when login fails', () async {
    final auth = AuthRepository(
      client: MockClient((_) async => http.Response('{"success":false}', 401)),
    );
    addTearDown(auth.dispose);
    await expectLater(auth.login('a@example.com', 'wrong'), throwsA(isA<AuthException>()));
    expect(await auth.accessToken(), isNull);
  });

  test('loads the signed-in user with a bearer token', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final auth = AuthRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/users/me');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response('{"success":true,"data":{"firstName":"Mona","email":"m@example.com"}}', 200);
    }));
    addTearDown(auth.dispose);
    final user = await auth.currentUser();
    expect(user?['firstName'], 'Mona');
  });

  test('returns no user when signed out', () async {
    final auth = AuthRepository(client: MockClient((_) async {
      fail('A signed-out user should not make a profile request');
    }));
    addTearDown(auth.dispose);
    expect(await auth.currentUser(), isNull);
  });

  test('registers and verifies with documented endpoints', () async {
    final paths = <String>[];
    final auth = AuthRepository(client: MockClient((request) async {
      paths.add(request.url.path);
      return http.Response('{"success":true,"data":{}}', 201);
    }));
    addTearDown(auth.dispose);
    await auth.register({'email': 'a@example.com'});
    await auth.verifyEmail('a@example.com', '123456');
    await auth.resendOtp('a@example.com');
    expect(paths, ['/api/v1/auth/register', '/api/v1/auth/verify-email', '/api/v1/auth/resend-otp']);
  });

  test('requests and submits a password reset', () async {
    final calls = <String>[];
    final auth = AuthRepository(client: MockClient((request) async {
      calls.add(request.url.path);
      if (request.url.path.endsWith('reset-password')) {
        expect(jsonDecode(request.body), {
          'email': 'a@example.com',
          'otp': '123456',
          'newPassword': 'new-password',
        });
      }
      return http.Response('{"success":true,"data":{}}', 200);
    }));
    addTearDown(auth.dispose);
    await auth.forgotPassword('a@example.com');
    await auth.resetPassword('a@example.com', '123456', 'new-password');
    expect(calls, ['/api/v1/auth/forgot-password', '/api/v1/auth/reset-password']);
  });

  test('saves the session returned by email verification', () async {
    final auth = AuthRepository(client: MockClient((_) async =>
      http.Response('{"success":true,"data":{"accessToken":"verified-token"}}', 200)));
    addTearDown(auth.dispose);
    expect(await auth.verifyEmail('a@example.com', '123456'), isTrue);
    expect(await auth.accessToken(), 'verified-token');
  });

  test('updates the profile name with a bearer token', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final auth = AuthRepository(client: MockClient((request) async {
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/users/me');
      expect(request.headers['Authorization'], 'Bearer token');
      expect(jsonDecode(request.body), {'firstName': 'Mona', 'lastName': 'Ali'});
      return http.Response('{"success":true,"data":{}}', 200);
    }));
    addTearDown(auth.dispose);
    await auth.updateName('Mona', 'Ali');
  });
}
