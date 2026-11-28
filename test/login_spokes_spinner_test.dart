import 'dart:async';

import 'package:campushub/module_app/screens/components/spokes_spinner.dart';
import 'package:campushub/module_app/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('spokes animate smoothly through a one-second revolution', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SpokesSpinner())),
    );

    final spinner = find.byType(SpokesSpinner);
    expect(spinner, findsOneWidget);
    expect(tester.getSize(spinner), const Size(22, 22));
    expect(find.descendant(of: spinner, matching: find.byType(CustomPaint)),
        findsWidgets);
    expect(
      find.descendant(of: spinner, matching: find.byType(ClipOval)),
      findsNothing,
    );

    final rotation = find.descendant(
      of: spinner,
      matching: find.byType(RotationTransition),
    );
    await tester.pump();
    final initial = tester.widget<RotationTransition>(rotation).turns.value;
    await tester.pump(const Duration(milliseconds: 250));
    final progressed = tester.widget<RotationTransition>(rotation).turns.value;
    expect((progressed - initial).abs(), greaterThan(.20));

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('login uses spokes only while authentication is pending', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    await http.runWithClient(
      () async {
        await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.first, 'test-student');
        await tester.enterText(fields.last, 'demo-password');

        final submit = find.widgetWithText(FilledButton, 'Log In');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump();

        expect(find.byKey(const ValueKey('login-spokes-spinner')),
            findsOneWidget);
        expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
            isNull);
        expect(find.text('Log In'), findsNothing);

        pending.complete(http.Response(
          '{"error":"Invalid username or password"}',
          401,
          headers: {'content-type': 'application/json'},
        ));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('login-spokes-spinner')),
            findsNothing);
        expect(find.widgetWithText(FilledButton, 'Log In'), findsOneWidget);
        expect(find.text('Invalid username or password'), findsOneWidget);
      },
      () => MockClient((request) => pending.future),
    );
  });
}
