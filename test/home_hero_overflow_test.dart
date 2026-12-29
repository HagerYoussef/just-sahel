import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_2/core/theme/app_theme.dart';
import 'package:project_2/features/home/data/properties_repository.dart';
import 'package:project_2/features/home/presentation/pages/home_screen.dart';
import 'package:project_2/l10n/app_localizations.dart';

void main() {
  testWidgets(
      'HomeScreen hero lays out without overflow on tall top safe-area insets and larger text scale',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = PropertiesRepository(
      client: MockClient(
        (_) async => http.Response('{"success":true,"data":[],"meta":{"pages":1}}', 200),
      ),
    );
    addTearDown(repo.dispose);

    for (final textScaler in [TextScaler.noScaling, const TextScaler.linear(1.3)]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(402, 874),
            padding: const EdgeInsets.only(top: 62, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 62, bottom: 34),
            textScaler: textScaler,
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            home: HomeScreen(propertiesRepository: repo),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
  });
}
