import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/newsletter_repository.dart';

void main() {
  test('submits the email to the documented endpoint', () async {
    final repository = NewsletterRepository(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/newsletter/subscribers');
      expect(jsonDecode(request.body), {
        'email': 'guest@example.com',
        'source': 'mobile-footer',
      });
      return http.Response('{"success":true,"data":{}}', 201);
    }));
    addTearDown(repository.dispose);
    await repository.subscribe('guest@example.com');
  });

  test('does not report success on an error response', () async {
    final repository = NewsletterRepository(
      client: MockClient((_) async => http.Response('{"success":false}', 400)),
    );
    addTearDown(repository.dispose);
    await expectLater(repository.subscribe('guest@example.com'), throwsException);
  });

  test('passes the form source for event subscriptions', () async {
    final repository = NewsletterRepository(client: MockClient((request) async {
      expect(jsonDecode(request.body)['source'], 'mobile-events');
      return http.Response('{"success":true}', 201);
    }));
    addTearDown(repository.dispose);
    await repository.subscribe('guest@example.com', source: 'mobile-events');
  });
}
