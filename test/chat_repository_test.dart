import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/chat_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads conversations and sends messages using the session', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = ChatRepository(client: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer token');
      if (request.method == 'POST') {
        expect(request.url.path, '/api/v1/chats/chat1/messages');
        expect(jsonDecode(request.body), {'content': 'Hello'});
      }
      return http.Response('{"success":true,"data":[]}', 200);
    }));
    addTearDown(repo.dispose);
    await repo.conversations();
    await repo.messages('chat1');
    await repo.send('chat1', 'Hello');
    await repo.markRead('chat1');
  });

  test('starts or opens a conversation for a property', () async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'token'});
    final repo = ChatRepository(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/chats');
      expect(jsonDecode(request.body), {'propertyId': 'p1'});
      return http.Response('{"success":true,"data":{"_id":"thread1"}}', 201);
    }));
    addTearDown(repo.dispose);
    expect(await repo.start('p1'), 'thread1');
  });
}
