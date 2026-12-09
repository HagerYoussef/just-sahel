import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_2/core/widgets/fade_in_up.dart';

void main() {
  testWidgets('animates its child after the configured delay', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: FadeInUp(delay: 100, child: Text('Content')),
    ));

    final fade = find.descendant(of: find.byType(FadeInUp), matching: find.byType(FadeTransition));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
  });

  testWidgets('shows content immediately when animations are disabled', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: FadeInUp(delay: 100, child: Text('Content')),
      ),
    ));

    final fade = find.descendant(of: find.byType(FadeInUp), matching: find.byType(FadeTransition));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
  });
}
