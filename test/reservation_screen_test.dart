import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:project_2/features/home/data/bookings_repository.dart';
import 'package:project_2/features/home/data/models/property_model.dart';
import 'package:project_2/features/home/presentation/pages/reservation_screen.dart';

void main() {
  testWidgets('does not submit an incomplete reservation', (tester) async {
    final repository = BookingsRepository(client: MockClient((_) async {
      fail('Incomplete reservations must not send a request');
    }));
    addTearDown(repository.dispose);
    final property = Property(
      id: 'p1',
      title: 'Villa',
      location: 'Marassi',
      price: 'EGP 1000',
      imageUrl: '',
      description: '',
      amenities: [],
      maxGuests: 2,
    );
    await tester.pumpWidget(MaterialApp(home: ReservationScreen(property: property, repository: repository)));
    await tester.ensureVisible(find.text('REQUEST BOOKING'));
    await tester.tap(find.text('REQUEST BOOKING'));
    await tester.pump();
    expect(find.text('Enter your details and select at least one night.'), findsOneWidget);
  });

  testWidgets('guest counter respects the property maximum', (tester) async {
    final repository = BookingsRepository(client: MockClient((_) async {
      fail('No request expected');
    }));
    addTearDown(repository.dispose);
    final property = Property(
      id: 'p1',
      title: 'Villa',
      location: 'Marassi',
      price: 'EGP 1000',
      imageUrl: '',
      description: '',
      amenities: [],
      maxGuests: 2,
    );
    await tester.pumpWidget(MaterialApp(home: ReservationScreen(property: property, repository: repository)));
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add_circle_outline)).onPressed, isNull);
  });
}
