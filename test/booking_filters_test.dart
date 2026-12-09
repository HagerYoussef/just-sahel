import 'package:flutter_test/flutter_test.dart';
import 'package:project_2/features/home/data/booking_filters.dart';

void main() {
  final now = DateTime.utc(2026, 8, 10);
  bool matches(Map<String, dynamic> booking, String filter, [String query = '']) =>
      matchesBookingFilter(booking, filter: filter, query: query, now: now);

  test('filters active and past bookings by checkout', () {
    final future = {'status': 'PAID', 'checkOut': '2026-08-12T00:00:00Z'};
    final past = {'status': 'APPROVED', 'checkOut': '2026-08-01T00:00:00Z'};
    expect(matches(future, 'UPCOMING'), isTrue);
    expect(matches(future, 'PAST'), isFalse);
    expect(matches(past, 'PAST'), isTrue);
    expect(matches(past, 'UPCOMING'), isFalse);
  });

  test('keeps cancelled bookings out of active and past results', () {
    final cancelled = {'status': 'CANCELLED', 'checkOut': '2026-08-12T00:00:00Z'};
    expect(matches(cancelled, 'CANCELLED / REJECTED'), isTrue);
    expect(matches(cancelled, 'UPCOMING'), isFalse);
    expect(matches(cancelled, 'PAST'), isFalse);
  });

  test('matches web status rules and compares calendar dates', () {
    final pending = {'status': 'PENDING', 'checkOut': '2026-08-01T00:00:00Z'};
    final today = {'status': 'APPROVED', 'checkOut': '2026-08-10T00:00:00Z'};
    expect(matches(pending, 'UPCOMING'), isTrue);
    expect(matches(pending, 'PAST'), isFalse);
    expect(matches(today, 'UPCOMING'), isTrue);
    expect(matches(today, 'PAST'), isFalse);
  });

  test('searches the populated property name and compound', () {
    final booking = {'propertyId': {'title': {'en': 'Seaside Villa'}, 'compound': {'en': 'Marassi'}}};
    expect(matches(booking, 'ALL', 'mArAsSi'), isTrue);
    expect(matches(booking, 'ALL', 'villa'), isTrue);
    expect(matches(booking, 'ALL', 'Telal'), isFalse);
  });

  test('past event tickets include pending tickets, as on the website', () {
    final event = {'isEvent': true, 'status': 'PENDING', 'checkOut': '2026-08-01'};
    expect(matches(event, 'PAST'), isTrue);
    expect(matches(event, 'UPCOMING'), isFalse);
  });
}
