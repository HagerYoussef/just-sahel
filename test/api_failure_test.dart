import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:project_2/core/network/api_failure.dart';

// The bodies below are the shapes the live API returned on 2026-12-08.
const String _unauthorized =
    '{"success":false,"error":{"code":"INVALID_CREDENTIALS","message":"Invalid email or password"}}';
const String _validation =
    '{"code":"VALIDATION_ERROR","message":"Validation failed",'
    '"details":[{"field":"email","rule":"string.email","message":"email must be an email"},'
    '{"field":"password","rule":"string.pattern.base","message":"Password must contain uppercase, lowercase, number and special character"}]}';

void main() {
  test('401 carries the server message, the status and the code', () {
    final failure = apiFailureFromResponse(
      http.Response(_unauthorized, 401),
      fallback: 'Sign in failed.',
    );

    expect(failure.message, 'Invalid email or password (HTTP 401 · INVALID_CREDENTIALS)');
    expect(failure.statusCode, 401);
    expect(failure.code, 'INVALID_CREDENTIALS');
    expect(describeError(failure, fallback: 'Sign in failed.'), failure.message);
  });

  test('400 carries the first field detail', () {
    final failure = apiFailureFromResponse(
      http.Response(_validation, 400),
      fallback: 'Registration failed.',
    );

    expect(
      failure.message,
      'Validation failed - email: email must be an email (HTTP 400 · VALIDATION_ERROR)',
    );
    expect(describeError(failure), failure.message);
  });

  test('a network failure with no body says so instead of failing silently', () {
    final text = describeError(
      http.ClientException('Connection closed before full header was received'),
      fallback: 'Could not load your stays.',
    );

    expect(
      text,
      'Could not reach Just Sahel. Check your connection and try again. (no response)',
    );

    expect(
      describeError(TimeoutException('slow')),
      'The server took too long to answer. Try again in a moment. (no response)',
    );
  });

  test('a non-JSON error page keeps the status visible', () {
    final failure = apiFailureFromResponse(
      http.Response('<html>Bad gateway</html>', 502),
      fallback: 'Could not load this home.',
    );

    expect(failure.message, 'Could not load this home. (HTTP 502)');
  });
}
