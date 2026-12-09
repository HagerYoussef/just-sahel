import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_2/features/sale/data/sale_listings_repository.dart';
import 'package:project_2/features/sale/presentation/pages/sale_listings_screen.dart';

class _FakeRepository extends SaleListingsRepository {
  _FakeRepository(this.listings);

  final List<SaleListing> listings;
  List<String> lastTypes = const [];
  String lastSort = 'newest';
  int lastPage = 1;
  int? lastPriceMin;
  int? lastPriceMax;

  @override
  Future<List<SaleListing>> list({
    int page = 1,
    int limit = 12,
    String query = '',
    List<String> types = const [],
    String sort = 'newest',
    int? priceMin,
    int? priceMax,
  }) async {
    lastTypes = types;
    lastSort = sort;
    lastPage = page;
    lastPriceMin = priceMin;
    lastPriceMax = priceMax;
    return listings;
  }

  @override
  Future<SaleListing> detail(String id) async => listings.first;
}

SaleListing _listing({String title = 'Chalet 12', bool priceOnRequest = false}) {
  return SaleListing.fromJson({
    'id': 'lst-1',
    'title': {'en': title, 'ar': 'شاليه'},
    'compound': {'en': 'Marassi', 'ar': 'مراسي'},
    'type': 'CHALET',
    'price': priceOnRequest ? null : 12500000,
    'priceOnRequest': priceOnRequest,
    'areaM2': 145,
    'bedrooms': 3,
    'bathrooms': 2,
    'finishing': 'FULLY_FINISHED',
    'market': 'PRIMARY',
    'status': 'PUBLISHED',
    'coverUrl': null,
    'photos': [
      {'url': '/uploads/b.jpg', 'order': 2},
      {'url': '/uploads/a.jpg', 'order': 1},
    ],
  });
}

void main() {
  test('parses a listing and orders photos', () {
    final listing = _listing();
    expect(listing.title, 'Chalet 12');
    expect(listing.compound, 'Marassi');
    expect(listing.price, 12500000);
    expect(listing.priceOnRequest, isFalse);
    expect(listing.photos.first, endsWith('/uploads/a.jpg'));
    expect(listing.coverUrl, endsWith('/uploads/a.jpg'));
  });

  test('treats a missing price as price on request', () {
    expect(_listing(priceOnRequest: true).priceOnRequest, isTrue);
  });

  testWidgets('shows listings from the repository', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SaleListingsScreen(repository: _FakeRepository([_listing()])),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Chalet 12'), findsOneWidget);
    expect(find.text('EGP 12,500,000'), findsOneWidget);
    expect(find.text('Marassi'), findsOneWidget);
    expect(find.text('3 bd'), findsOneWidget);
  });

  testWidgets('shows price on request when no price is set', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SaleListingsScreen(repository: _FakeRepository([_listing(priceOnRequest: true)])),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Price on request'), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SaleListingsScreen(repository: _FakeRepository(const [])),
    ));
    await tester.pumpAndSettle();

    expect(find.text('No homes match yet'), findsOneWidget);
  });

  testWidgets('the filter sheet sends the website filters', (tester) async {
    final repository = _FakeRepository([_listing()]);
    await tester.pumpWidget(MaterialApp(home: SaleListingsScreen(repository: repository)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chalet').last);
    await tester.tap(find.text('Price: low to high'));
    await tester.tap(find.text('5M - 10M'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SHOW HOMES'));
    await tester.pumpAndSettle();

    expect(repository.lastTypes, ['CHALET']);
    expect(repository.lastSort, 'priceAsc');
    expect(repository.lastPriceMin, 5000000);
    expect(repository.lastPriceMax, 10000000);
    expect(find.text('Filters (3)'), findsOneWidget);
  });
}
