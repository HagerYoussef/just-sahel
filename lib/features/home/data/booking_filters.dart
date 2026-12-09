bool matchesBookingFilter(
  Map<String, dynamic> booking, {
  required String filter,
  required String query,
  required DateTime now,
}) {
  final rawStatus = booking['status'];
  final status = rawStatus is String ? rawStatus.toUpperCase() : '';
  final cancelled = status == 'CANCELLED' || status == 'REJECTED';
  final rawCheckOut = booking['checkOut'];
  final checkOut = rawCheckOut is String && rawCheckOut.length >= 10
      ? rawCheckOut.substring(0, 10)
      : '';
  final today = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  final isEvent = booking['isEvent'] == true;
  final past = (isEvent || status == 'APPROVED' || status == 'PAID') &&
      checkOut.isNotEmpty && checkOut.compareTo(today) < 0;
  if (filter == 'CANCELLED / REJECTED' && !cancelled) return false;
  if (filter == 'UPCOMING' && (cancelled || past || !['PENDING', 'APPROVED', 'PAID'].contains(status))) return false;
  if (filter == 'PAST' && (cancelled || !past)) return false;
  if (query.trim().isEmpty) return true;

  final property = booking['propertyId'];
  if (property is! Map) return false;
  final title = property['title'];
  final compound = property['compound'];
  final values = [
    if (title is String) title,
    if (title is Map && title['en'] is String) title['en'] as String,
    if (compound is String) compound,
    if (compound is Map && compound['en'] is String) compound['en'] as String,
  ];
  return values.any((value) => value.toLowerCase().contains(query.trim().toLowerCase()));
}
