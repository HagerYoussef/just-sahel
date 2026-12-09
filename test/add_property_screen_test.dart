import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_2/features/home/data/compounds_repository.dart';
import 'package:project_2/features/owner_dashboard/data/owner_repository.dart';
import 'package:project_2/features/owner_dashboard/presentation/pages/add_property_screen.dart';

class _FakeCompounds extends CompoundsRepository {
  @override
  Future<List<Compound>> fetch() async => const [
        Compound(name: 'Hacienda White', propertyCount: 4),
        Compound(name: 'Marassi', propertyCount: 9),
      ];

  @override
  void dispose() {}
}

class _FakeOwnerRepository extends OwnerRepository {
  Map<String, dynamic>? submitted;

  @override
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
    submitted = {
      'title': title,
      'description': description,
      'type': type,
      'bedrooms': bedrooms,
      'bathrooms': bathrooms,
      'maxGuests': maxGuests,
      'basePrice': basePrice,
      'compound': compound,
      'googleMapsUrl': googleMapsUrl,
      'lat': lat,
      'lng': lng,
    };
    return 'property-1';
  }

  Map<String, dynamic>? updated;

  @override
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
    updated = {
      'id': id,
      'title': title,
      'description': description,
      'type': type,
      'bedrooms': bedrooms,
      'basePrice': basePrice,
    };
    return id;
  }


  @override
  void dispose() {}
}

void main() {
  testWidgets('add property submits the typed values to the API', (tester) async {
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final repository = _FakeOwnerRepository();
    await tester.pumpWidget(MaterialApp(
      home: AddPropertyScreen(repository: repository, compoundsRepository: _FakeCompounds()),
    ));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(5));
    await tester.enterText(fields.at(0), 'Dune House');
    await tester.enterText(fields.at(1), '3');
    await tester.enterText(fields.at(2), '2');
    await tester.enterText(fields.at(3), '6');
    await tester.enterText(fields.at(4), '1800');
    await tester.pump();

    final villa = find.text('Villa');
    await tester.ensureVisible(villa);
    await tester.pumpAndSettle();
    await tester.tap(villa);
    await tester.pumpAndSettle();

    // Two continues reach the last step, then the button submits.
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    final storyFields = find.byType(TextField);
    await tester.enterText(storyFields.at(0), 'https://maps.app.goo.gl/x');
    await tester.enterText(storyFields.at(1), 'A quiet house on the dune.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SUBMIT LISTING'));
    await tester.pumpAndSettle();

    expect(repository.submitted, isNotNull);
    expect(repository.submitted!['title'], 'Dune House');
    expect(repository.submitted!['type'], 'VILLA');
    expect(repository.submitted!['bedrooms'], 3);
    expect(repository.submitted!['bathrooms'], 2);
    expect(repository.submitted!['maxGuests'], 6);
    expect(repository.submitted!['basePrice'], 1800);
    expect(repository.submitted!['description'], 'A quiet house on the dune.');
  });

  testWidgets('editing a listing prefills the form and saves through update', (tester) async {
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final repository = _FakeOwnerRepository();
    await tester.pumpWidget(MaterialApp(
      home: AddPropertyScreen(
        repository: repository,
        compoundsRepository: _FakeCompounds(),
        property: {
          'id': 'prop-9',
          'title': {'en': 'Dune House'},
          'description': {'en': 'A quiet house on the dune.'},
          'compound': {'en': 'Marassi'},
          'type': 'VILLA',
          'bedrooms': 3,
          'bathrooms': 2,
          'maxGuests': 6,
          'basePrice': 1800,
          'amenities': ['pool'],
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Dune House'), findsOneWidget);
    expect(find.text('Marassi'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Dune House II');
    await tester.pumpAndSettle();

    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();

    expect(repository.updated, isNotNull);
    expect(repository.updated!['id'], 'prop-9');
    expect(repository.updated!['title'], 'Dune House II');
    expect(repository.updated!['bedrooms'], 3);
    expect(repository.submitted, isNull);
  });
}
