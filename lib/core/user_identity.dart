/// Helpers for showing the signed-in account's name and initials.
///
/// Mirrors the web Navbar, which builds the display name from the account's
/// first and last name and derives initials from the first two words.
String userDisplayName(Map<String, dynamic>? user) {
  if (user == null) return '';
  final first = (user['firstName'] as String?)?.trim() ?? '';
  final last = (user['lastName'] as String?)?.trim() ?? '';
  final name = [first, last].where((part) => part.isNotEmpty).join(' ').trim();
  if (name.isNotEmpty) return name;
  final email = (user['email'] as String?)?.trim() ?? '';
  if (email.isNotEmpty) return email.split('@').first;
  return '';
}

String userInitials(Map<String, dynamic>? user) {
  final name = userDisplayName(user);
  if (name.isEmpty) return 'JS';
  final parts = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

String userFirstName(Map<String, dynamic>? user) {
  final name = userDisplayName(user);
  if (name.isEmpty) return '';
  return name.split(RegExp(r'\s+')).first;
}
