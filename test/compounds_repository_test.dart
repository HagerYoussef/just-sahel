import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/compounds_repository.dart';

void main() {
  test('loads compound names and listing counts from the API', () async {
    final repository = CompoundsRepository(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/compounds');
      return http.Response(
        '{"success":true,"data":[{"name":{"en":"Marassi"},"propertyCount":1}]}',
        200,
      );
    }));
    addTearDown(repository.dispose);
    final compounds = await repository.fetch();
    expect(compounds.single.name, 'Marassi');
    expect(compounds.single.propertyCount, 1);
  });

  test('reports failed responses instead of showing fake data', () async {
    final repository = CompoundsRepository(
      client: MockClient((_) async => http.Response('error', 500)),
    );
    addTearDown(repository.dispose);
    await expectLater(repository.fetch(), throwsException);
  });
}
