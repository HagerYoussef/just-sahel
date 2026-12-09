import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// One readable line for any API failure, so whoever is using the app can read
/// the reason and send it on: the server's own message, the first field detail,
/// then the HTTP status and error code in brackets.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

/// Builds the sentence from the parts of an API error body:
/// `{ success: false, error: { code, message, details: [{ field, message }] } }`.
String describeApiFailure({
  int? statusCode,
  Object? body,
  String? fallback,
}) {
  String? message;
  String? code;
  String? fieldDetail;
  if (body is Map) {
    // The API answers two ways: {success: false, error: {code, message,
    // details}} and, for validation failures, {code, message, details}.
    final error = body['error'] is Map ? body['error'] as Map : body;
    if (error['message'] is String) message = error['message'] as String;
    if (error['code'] is String) code = error['code'] as String;
    final details = error['details'];
    if (details is List && details.isNotEmpty) {
      final first = details.first;
      if (first is Map && first['message'] is String) {
        final field = first['field'] is String ? first['field'] as String : '';
        fieldDetail = field.isEmpty
            ? first['message'] as String
            : '$field: ${first['message']}';
      }
    }
  }

  final head = message ?? fallback ?? 'The request failed.';
  final text = fieldDetail == null ? head : '$head - $fieldDetail';
  final trailer = <String>[
    if (statusCode != null) 'HTTP $statusCode',
    if (code != null) code,
  ].join(' · ');
  return trailer.isEmpty ? text : '$text ($trailer)';
}

/// An [ApiException] built from an HTTP response the app could not use.
ApiException apiFailureFromResponse(http.Response response, {String? fallback}) {
  Object? body;
  if (response.body.isNotEmpty) {
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      body = null;
    }
  }
  String? code;
  if (body is Map) {
    final error = body['error'];
    if (error is Map && error['code'] is String) code = error['code'] as String;
  }
  return ApiException(
    describeApiFailure(statusCode: response.statusCode, body: body, fallback: fallback),
    statusCode: response.statusCode,
    code: code,
  );
}

/// Turns anything thrown while calling the API into a readable sentence. An
/// [ApiException] passes through untouched; a dead connection, a timeout or an
/// unreadable body each say what happened instead of "something went wrong".
String describeError(Object error, {String? fallback}) {
  if (error is ApiException) return error.message;
  if (error is TimeoutException) {
    return 'The server took too long to answer. Try again in a moment. (no response)';
  }
  if (error is SocketException || error is http.ClientException) {
    return 'Could not reach Just Sahel. Check your connection and try again. (no response)';
  }
  final base = fallback ?? 'The request failed.';
  return '$base (${error.runtimeType})';
}
