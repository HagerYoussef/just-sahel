import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/features/auth/data/auth_repository.dart';
import 'package:project_2/features/auth/presentation/pages/login_screen.dart';

// The two bodies below are copied from the live API on 2026-12-08.
const String _liveBadCredentials =
    '{"success":false,"error":{"code":"INVALID_CREDENTIALS","message":"Invalid email or password"}}';
const String _liveRegisterValidation =
    '{"success":false,"error":{"code":"VALIDATION_ERROR","message":"Validation failed",'
    '"details":[{"field":"email","rule":"string.email","message":"email must be an email"},'
    '{"field":"password","rule":"string.pattern.base","message":"Password must contain uppercase, lowercase, number and special character from [#?!@\$%^&*-]"}]}}';

void main() {
  test('login surfaces the API message for bad credentials', () async {
    final repository = AuthRepository(
      client: MockClient((request) async => http.Response(_liveBadCredentials, 401)),
    );

    await expectLater(
      repository.login('nobody@example.com', 'wrongpass1'),
      throwsA(isA<AuthException>().having(
        (error) => error.message,
        'message',
        'Invalid email or password (HTTP 401 · INVALID_CREDENTIALS)',
      )),
    );
  });

  test('register surfaces the first validation problem', () async {
    final repository = AuthRepository(
      client: MockClient((request) async => http.Response(_liveRegisterValidation, 400)),
    );

    await expectLater(
      repository.register({'email': 'not-an-email'}),
      throwsA(isA<AuthException>().having(
        (error) => error.message,
        'message',
        'Validation failed - email: email must be an email '
        '(HTTP 400 · VALIDATION_ERROR)',
      )),
    );
  });

  testWidgets('the eye icon shows and hides the password', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    TextField passwordField() => tester
        .widgetList<TextField>(find.byType(TextField))
        .firstWhere((field) => field.obscureText || field.decoration?.hintText == '••••••••');

    expect(passwordField().obscureText, isTrue);

    final eye = find.byIcon(Icons.visibility_outlined).first;
    await tester.ensureVisible(eye);
    await tester.pumpAndSettle();
    await tester.tap(eye);
    await tester.pump();

    expect(passwordField().obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    final eyeOff = find.byIcon(Icons.visibility_off_outlined).first;
    await tester.ensureVisible(eyeOff);
    await tester.pumpAndSettle();
    await tester.tap(eyeOff);
    await tester.pump();

    expect(passwordField().obscureText, isTrue);
  });
}
