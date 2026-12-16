import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:campushub/module_app/widgets/six_digit_code_input.dart';
import 'package:campushub/module_app/screens/components/account_recovery_dialog.dart';

void main() {
  testWidgets('numeric input advances and six-digit paste fills every box', (
    tester,
  ) async {
    String value = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SixDigitCodeInput(onChanged: (code) => value = code),
        ),
      ),
    );
    await tester.pump();
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(6));
    expect(tester.widget<TextField>(fields.first).focusNode!.hasFocus, isTrue);
    await tester.enterText(fields.first, 'a1');
    expect(value, '1');
    expect(tester.widget<TextField>(fields.at(1)).focusNode!.hasFocus, isTrue);
    await tester.enterText(fields.at(1), '234567');
    for (var i = 0; i < 6; i++) {
      expect(
        tester.widget<TextField>(fields.at(i)).controller!.text,
        '${i + 2}',
      );
    }
    expect(value, '234567');
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(RegExp('Verification code digit')),
      findsNWidgets(6),
    );
    semantics.dispose();
  });

  testWidgets('backspace in an empty box returns to the previous digit', (
    tester,
  ) async {
    String value = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SixDigitCodeInput(onChanged: (code) => value = code),
        ),
      ),
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '1');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(tester.widget<TextField>(fields.first).focusNode!.hasFocus, isTrue);
    expect(value, '');
  });

  testWidgets(
    'sending recovery code opens OTP step with 6 cards and accessible Resend Code',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var sendCalls = 0;
      final client = MockClient((request) async {
        sendCalls++;
        return http.Response(
          jsonEncode({
            'message': 'Verification Code Sent',
            'email_sent': true,
            'masked_email': 'ow***@example.com',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
          ),
        );
        expect(find.text('I already have a code'), findsNothing);
        await tester.tap(
          find.widgetWithText(FilledButton, 'Send Verification Code'),
        );
        await tester.pumpAndSettle();
        expect(sendCalls, 1);
        expect(find.text('Verify Your Account'), findsOneWidget);
        expect(
          find.textContaining('ow***@example.com', findRichText: true),
          findsOneWidget,
        );
        expect(find.byType(TextField), findsNWidgets(6));
        for (var i = 0; i < 6; i++) {
          expect(find.byKey(ValueKey('otp-card-$i')), findsOneWidget);
        }
        expect(find.text('Verify Code'), findsOneWidget);
        final resend = find.byKey(const ValueKey('recovery-resend-text'));
        expect(resend, findsOneWidget);
        expect(find.textContaining('Resend in '), findsOneWidget);
        expect(tester.widget<TextButton>(resend).onPressed, isNull);
        // Advance past the 60s cooldown so Resend again becomes active and triggers a resend.
        await tester.pump(const Duration(seconds: 61));
        expect(find.text('Resend Code'), findsOneWidget);
        await tester.tap(resend);
        await tester.pumpAndSettle();
        expect(sendCalls, 2);
        expect(tester.takeException(), isNull);
        // Clean up dialog timer before teardown.
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'initial verification shows saved email without asking for it again',
    (tester) async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'message': 'Verification Code Sent',
            'email_sent': true,
            'masked_email': 'ow***@example.com',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(
              initialEmail: 'owner@example.com',
              verificationToken: 'test-session-token',
            ),
          ),
        );
        expect(find.text('Verify Email'), findsOneWidget);
        expect(find.text('ow***@example.com'), findsOneWidget);
        expect(find.byType(TextFormField), findsNothing);
        expect(find.text('I already have a code'), findsNothing);
        await tester.tap(
          find.widgetWithText(FilledButton, 'Send Verification Code'),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNWidgets(6));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets('code boxes fit large text on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 720),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: SixDigitCodeInput(onChanged: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final fields = find.byType(TextField);
    expect(tester.getRect(fields.last).right, lessThanOrEqualTo(320));
    for (var i = 0; i < 6; i++) {
      expect(find.byKey(ValueKey('otp-card-$i')), findsOneWidget);
    }
  });

  testWidgets(
    'inline Email and SMS tabs switch input cleanly and send SMS OTP payload',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? lastPayload;
      final client = MockClient((request) async {
        lastPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'message': 'Verification Code Sent',
            'sms_sent': true,
            'masked_email': '+63917***4567',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
          ),
        );
        expect(
          find.byKey(const ValueKey('recovery-channel-tabs')),
          findsOneWidget,
        );
        expect(find.text('Recovery action'), findsNothing);
        expect(find.byType(DropdownButtonFormField<String>), findsNothing);
        expect(
          find.text('Email Address *', findRichText: true),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('recovery-email-input')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('recovery-phone-input')),
          findsNothing,
        );
        final sendFinder = find.widgetWithText(
          FilledButton,
          'Send Verification Code',
        );
        expect(tester.widget<FilledButton>(sendFinder).onPressed, isNotNull);

        await tester.tap(
          find.byKey(const ValueKey('recovery-channel-tab-sms')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Mobile Number *', findRichText: true),
          findsOneWidget,
        );
        final phoneField = find.byKey(const ValueKey('recovery-phone-input'));
        expect(phoneField, findsOneWidget);
        expect(
          find.byKey(const ValueKey('recovery-email-input')),
          findsNothing,
        );
        expect(tester.widget<FilledButton>(sendFinder).onPressed, isNotNull);

        await tester.enterText(phoneField, '09171234567');
        await tester.tap(sendFinder);
        await tester.pumpAndSettle();
        expect(lastPayload?['channel'], 'sms');
        expect(lastPayload?['phone'], '09171234567');
        expect(find.text('Verify Your Account'), findsOneWidget);
        expect(
          find.textContaining('+63917***4567', findRichText: true),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'username recovery uses selected purpose and reveals username after proof',
    (tester) async {
      final payloads = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        payloads.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(
            request.url.path.endsWith('/verify/')
                ? {'username': 'recovered-user'}
                : {
                    'masked_email': 'ow***@example.com',
                    'expires_in': 600,
                    'resend_after': 60,
                  },
          ),
          200,
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('recovery-purpose-username')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Send Verification Code'),
        );
        await tester.pumpAndSettle();
        expect(payloads.single['purpose'], 'username');
        expect(
          find.textContaining(RegExp(r'Code expires in (10:00|09:5[0-9])')),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField).first, '123456');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Verify Code'));
        await tester.pumpAndSettle();
        expect(payloads.last['purpose'], 'username');
        expect(find.text('Username Recovered'), findsOneWidget);
        expect(find.text('recovered-user'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets('server expiry disables OTP and offers a fresh code', (
    tester,
  ) async {
    var sends = 0;
    final client = MockClient((request) async {
      sends++;
      return http.Response(
        jsonEncode({
          'masked_email': 'ow***@example.com',
          'expires_in': 3,
          'resend_after': 1,
        }),
        200,
      );
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
        ),
      );
      await tester.tap(
        find.widgetWithText(FilledButton, 'Send Verification Code'),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Code expired'), findsOneWidget);
      expect(find.text('Request New Code'), findsOneWidget);
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.enabled, isFalse);
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Request New Code'));
      await tester.pumpAndSettle();
      expect(sends, 2);
      expect(find.text('Verify Code'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets(
    'changing contact keeps resend cooldown and allows another destination',
    (tester) async {
      var sends = 0;
      final client = MockClient((request) async {
        sends++;
        return http.Response(
          jsonEncode({
            'masked_email': 'ow***@example.com',
            'expires_in': 900,
            'resend_after': 60,
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
          ),
        );
        await tester.tap(
          find.widgetWithText(FilledButton, 'Send Verification Code'),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('recovery-change-email-text')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Send code in '), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await tester.enterText(
          find.byKey(const ValueKey('recovery-email-input')),
          'another@example.com',
        );
        await tester.pumpAndSettle();
        expect(find.text('Send Verification Code'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('recovery-email-input')),
          'owner@example.com',
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        await tester.pump(const Duration(seconds: 61));
        expect(find.text('Send Verification Code'), findsOneWidget);
        expect(sends, 1);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets(
    'invalid OTP shows red borders, editing clears error, server expiry offers retry',
    (tester) async {
      var verifies = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/verify/')) {
          verifies++;
          return http.Response(
            jsonEncode({
              'error': verifies == 1
                  ? 'Invalid verification code.'
                  : 'This verification code has expired.',
            }),
            400,
          );
        }
        return http.Response(
          jsonEncode({
            'masked_email': 'ow***@example.com',
            'expires_in': 900,
            'resend_after': 1,
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: AccountRecoveryDialog(initialEmail: 'owner@example.com'),
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('recovery-purpose-username')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('recovery-channel-tab-sms')),
          findsNothing,
        );
        await tester.tap(
          find.widgetWithText(FilledButton, 'Send Verification Code'),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '123456');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Verify Code'));
        await tester.pumpAndSettle();
        expect(find.text('Invalid verification code.'), findsOneWidget);
        expect(
          tester
              .widget<SixDigitCodeInput>(find.byType(SixDigitCodeInput))
              .invalid,
          isTrue,
        );
        await tester.enterText(find.byType(TextField).first, '654321');
        await tester.pumpAndSettle();
        expect(find.text('Invalid verification code.'), findsNothing);
        expect(
          tester
              .widget<SixDigitCodeInput>(find.byType(SixDigitCodeInput))
              .invalid,
          isFalse,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Verify Code'));
        await tester.pumpAndSettle();
        expect(find.text('Code expired'), findsOneWidget);
        expect(find.text('Request New Code'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );
}
