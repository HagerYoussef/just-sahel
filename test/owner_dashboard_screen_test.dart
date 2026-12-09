import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_2/features/owner_dashboard/data/owner_repository.dart';
import 'package:project_2/features/owner_dashboard/presentation/pages/owner_dashboard_screen.dart';

class _FakeOwnerRepository extends OwnerRepository {
  _FakeOwnerRepository();

  @override
  Future<List<Map<String, dynamic>>> incomingBookings({String? status}) async => [
        {
          'id': 'b1',
          'status': 'PENDING',
          'checkIn': '2026-12-12T00:00:00.000Z',
          'checkOut': '2026-12-16T00:00:00.000Z',
          'guests': 4,
          'totalPrice': 7200,
          'guestName': 'Ahmed Hassan',
          'userId': {'firstName': 'Ahmed', 'lastName': 'Hassan'},
          'propertyId': {
            'title': {'en': 'The Ribside Estate', 'ar': 'ذا ريبسايد'},
            'compound': {'en': 'Hacienda White'},
          },
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> myProperties() async => [
        {
          'id': 'p1',
          'status': 'APPROVED',
          'title': {'en': 'Villa Sauce', 'ar': 'فيلا صوص'},
          'compound': {'en': 'Hacienda White'},
          'type': 'CHALET',
          'bedrooms': 2,
          'maxGuests': 5,
          'basePrice': 2500,
          'markupPrice': 2300,
          'amenities': ['wifi', 'pool'],
        },
      ];

  @override
  Future<Map<String, dynamic>> currentUser() async => {'balance': 5200};

  @override
  Future<List<Map<String, dynamic>>> myWithdrawals() async => [
        {'amount': 1000, 'status': 'PENDING'},
      ];

  @override
  void dispose() {}
}

void main() {
  testWidgets('owner dashboard shows live bookings, listings and balance', (tester) async {
    tester.view.physicalSize = const Size(1600, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: OwnerDashboardScreen(repository: _FakeOwnerRepository()),
    ));
    await tester.pumpAndSettle();

    // Balance is the user balance minus the pending withdrawal.
    expect(find.text('EGP 4,200'), findsOneWidget);
    // Real booking on the default BOOKINGS tab.
    expect(find.text('The Ribside Estate'), findsOneWidget);
    expect(find.text('Ahmed Hassan'), findsOneWidget);
    expect(find.text('EGP 7,200'), findsOneWidget);
    // No hardcoded sample guests survive.
    expect(find.text('Sarah Miller'), findsNothing);

    await tester.tap(find.text('LISTINGS'));
    await tester.pumpAndSettle();
    expect(find.text('Villa Sauce'), findsOneWidget);
    expect(find.text('Hacienda White'), findsOneWidget);
  });
}
