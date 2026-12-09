import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_failure.dart';

export '../../../core/network/api_failure.dart';

/// Kept for the auth screens; every API failure in the app is an
/// [ApiException], which carries the status and code as well.
class AuthException extends ApiException {
  const AuthException(super.message, {super.statusCode, super.code});
}

class AuthRepository {
  AuthRepository({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  final http.Client _client;
  final FlutterSecureStorage _storage;
  static const tokenKey = 'accessToken';

  /// The auth screens catch [AuthException]; the text, status and code come
  /// from the shared API-failure helper so every screen reads the same way.
  static AuthException _authFailure(http.Response response, String fallback) {
    final failure = apiFailureFromResponse(response, fallback: fallback);
    return AuthException(
      failure.message,
      statusCode: failure.statusCode,
      code: failure.code,
    );
  }

  Future<void> login(String email, String password) async {
    final response = await _client.post(
      Uri.parse('https://justsahel.com/api/v1/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    ).timeout(const Duration(seconds: 15));
    final dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(describeApiFailure(
        statusCode: response.statusCode,
        body: response.body,
        fallback: 'Unable to sign in. Please try again.',
      ));
    }
    if (response.statusCode != 200 || body is! Map || body['success'] != true) {
      // Show what the API actually said (bad credentials, unverified email,
      // rate limit) instead of a blanket failure.
      throw _authFailure(response, 'Sign in failed. Check your details and try again.');
    }
    final data = body['data'];
    final token = data is Map ? data['accessToken'] : null;
    if (token is! String || token.isEmpty) {
      throw const AuthException('Invalid response from the server.');
    }
    await _storage.write(key: tokenKey, value: token);
  }

  Future<void> register(Map<String, dynamic> data) =>
      _postPublic('/api/v1/auth/register', data);

  Future<bool> verifyEmail(String email, String otp) async {
    final data = await _postPublic('/api/v1/auth/verify-email', {'email': email, 'otp': otp});
    final token = data is Map ? data['accessToken'] : null;
    if (token is String && token.isNotEmpty) {
      await _storage.write(key: tokenKey, value: token);
      return true;
    }
    return false;
  }

  Future<void> resendOtp(String email) =>
      _postPublic('/api/v1/auth/resend-otp', {'email': email});

  Future<void> forgotPassword(String email) =>
      _postPublic('/api/v1/auth/forgot-password', {'email': email});

  Future<void> resetPassword(String email, String otp, String password) =>
      _postPublic('/api/v1/auth/reset-password', {
        'email': email,
        'otp': otp,
        'newPassword': password,
      });

  /// The API's own error message, with the first field-level validation
  /// problem appended, so a rejected form says which field was wrong.

  Future<dynamic> _postPublic(String path, Map<String, dynamic> data) async {
    final response = await _client.post(
      Uri.https('justsahel.com', path),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    ).timeout(const Duration(seconds: 15));
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(describeApiFailure(
        statusCode: response.statusCode,
        body: response.body,
        fallback: 'Unable to complete the request. Please try again.',
      ));
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true) {
      throw _authFailure(response, 'Unable to complete the request. Please try again.');
    }
    return body['data'];
  }

  Future<String?> accessToken() => _storage.read(key: tokenKey);

  Future<Map<String, dynamic>?> currentUser() async {
    final token = await accessToken();
    if (token == null || token.isEmpty) return null;
    final response = await _client.get(
      Uri.parse('https://justsahel.com/api/v1/users/me'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      throw _authFailure(response, 'Your session has expired. Please sign in again.');
    }
    if (response.statusCode != 200) {
      throw _authFailure(response, 'Unable to load your profile. Please try again.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map || body['success'] != true || body['data'] is! Map) {
      throw const AuthException('Invalid profile response.');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  Future<void> updateName(String firstName, String lastName) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to update your profile.');
    }
    final response = await _client.patch(
      Uri.parse('https://justsahel.com/api/v1/users/me'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'firstName': firstName, 'lastName': lastName}),
    ).timeout(const Duration(seconds: 15));
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(describeApiFailure(
        statusCode: response.statusCode,
        body: response.body,
        fallback: 'Could not update your profile. Please try again.',
      ));
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true) {
      throw _authFailure(response, 'Could not update your profile. Please try again.');
    }
  }

  /// Replaces the profile photo. The API takes a multipart PUT with the file
  /// under `profilePicture`, accepts PNG, JPEG and WebP up to 10 MB, and
  /// answers with the updated user.
  Future<Map<String, dynamic>> uploadAvatar(String path) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to change your photo.');
    }
    final request = http.MultipartRequest(
      'PUT',
      Uri.parse('https://justsahel.com/api/v1/users/me/avatar'),
    )..headers['Authorization'] = 'Bearer $token';
    request.files.add(await http.MultipartFile.fromPath('profilePicture', path));
    final streamed = await _client.send(request).timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(describeApiFailure(
        statusCode: response.statusCode,
        body: response.body,
        fallback: 'Could not update your photo.',
      ));
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true) {
      throw _authFailure(response, 'Could not update your photo.');
    }
    final data = body['data'];
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  /// Changing the password revokes every session, so the fresh token the API
  /// returns replaces the one on this device.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to change your password.');
    }
    final response = await _client.patch(
      Uri.parse('https://justsahel.com/api/v1/auth/change-password'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'currentPassword': currentPassword, 'newPassword': newPassword}),
    ).timeout(const Duration(seconds: 15));
    dynamic body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(describeApiFailure(
        statusCode: response.statusCode,
        body: response.body,
        fallback: 'Could not change your password.',
      ));
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body is! Map || body['success'] != true) {
      throw _authFailure(response, 'Could not change your password.');
    }
    final data = body['data'];
    final fresh = data is Map ? data['accessToken'] : null;
    if (fresh is String && fresh.isNotEmpty) {
      await _storage.write(key: tokenKey, value: fresh);
    }
  }

  /// Permanently deletes the signed-in account (DELETE /users/me).
  ///
  /// The API refuses with 409 ACCOUNT_DELETE_BLOCKED while the account still
  /// holds a balance, a pending withdrawal, open or upcoming bookings or
  /// upcoming event tickets, and says which one in its message; that message is
  /// shown to the person as it came.
  Future<void> deleteAccount() async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Please sign in to delete your account.');
    }
    final response = await _client.delete(
      Uri.parse('https://justsahel.com/api/v1/users/me'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode == 401) {
      throw _authFailure(response, 'Your session has expired. Please sign in again.');
    }
    if (response.statusCode != 200) {
      throw _authFailure(response, 'Could not delete account.');
    }
    await logout();
  }

  Future<void> logout() => _storage.delete(key: tokenKey);
  void dispose() => _client.close();
}
