import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:campushub/module_app/screens/profile_setup_screen.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/session/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final masters = {
    'programs': [
      {'id': 1, 'code': 'BSIT', 'name': 'Information Technology'},
      {'id': 2, 'code': 'BTLED', 'name': 'Technology and Livelihood Education'},
    ],
    'majors': [
      {'id': 3, 'program_id': 2, 'code': 'HE', 'name': 'Home Economics'},
    ],
  };
  final savedUser = {
    'id': 1,
    'username': 'student',
    'user_type': 'student',
    'program_id': 2,
    'major_id': 3,
    'program': 'BTLED',
    'major': 'Home Economics',
    'profile_completed': true,
  };

  test(
    'Profile sends real numeric academic identifiers and persists them',
    () async {
      SharedPreferences.setMockInitialValues({
        'campushub_logged_user': jsonEncode({'id': 1}),
        'campushub_chat_token': 'test-token',
      });
      await http.runWithClient(
        () async {
          final result = await AuthService.completeProfile(
            token: 'test-token',
            userType: 'student',
            institutionalId: '2026001234',
            contactNumber: '09171234567',
            programId: 2,
            majorId: 3,
          );
          expect(result.success, true);
          await SessionService.updateUser(result.user!);
          final loaded = await SessionService.loadUser();
          expect(loaded!.programId, 2);
          expect(loaded.majorId, 3);
          expect(loaded.major, 'Home Economics');
        },
        () => MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['program_id'], 2);
          expect(body['major_id'], 3);
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(jsonEncode({'user': savedUser}), 200);
        }),
      );
    },
  );

  testWidgets(
    'Student must choose Program and BTLED Major on a phone viewport',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            const MaterialApp(home: ProfileSetupScreen()),
          );
          await tester.pumpAndSettle();
          expect(find.text('Set Up Profile'), findsOneWidget);
          expect(tester.widget<OnboardingStepProgressBar>(find.byType(OnboardingStepProgressBar)).step, 1);
          await tester.tap(find.byKey(const ValueKey('account-type-student')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
          expect(tester.widget<OnboardingStepProgressBar>(find.byType(OnboardingStepProgressBar)).step, 2);
          expect(find.text('Your Student Details'), findsOneWidget);
          await tester.enterText(
            find.byType(TextFormField).first,
            '2026001234',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('profile-program-picker')));
          await tester.pumpAndSettle();
          expect(
            find.text('BS Information Technology (BSIT)'),
            findsOneWidget,
          );
          await tester.tap(
            find.text('Bachelor of Technology and Livelihood Education (BTLED)'),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('profile-major-picker')),
            findsOneWidget,
          );
          final nextBtnBeforeMajor = tester.widget<FilledButton>(
            find.byKey(const ValueKey('profile-setup-primary-action')),
          );
          expect(nextBtnBeforeMajor.onPressed, isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey('profile-major-picker')),
          );
          await tester.tap(find.byKey(const ValueKey('profile-major-picker')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Home Economics').last);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('profile-year-section-input')),
            '4-A',
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
          expect(tester.widget<OnboardingStepProgressBar>(find.byType(OnboardingStepProgressBar)).step, 3);
          expect(find.text('Your Contact Number'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async => http.Response(jsonEncode(masters), 200),
        ),
      );
    },
  );

  testWidgets('Academic API failure offers Retry instead of fake programs', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: ProfileSetupScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-type-student')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.text('Unable to load programs. Check your connection and retry.'),
        findsOneWidget,
      );
      expect(find.text('BSIT'), findsNothing);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async => http.Response('Unavailable', 503)));
  });

  for (final (width, scale, keyboard) in [
    (390.0, 1.0, 0.0),
    (320.0, 2.0, 260.0),
  ]) {
    testWidgets(
      'onboarding actions stay at the safe bottom above the keyboard at $width/$scale',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.reset);
        final capture = GlobalKey();
        final directory = Platform.environment['PROFILE_SETUP_REVIEW_DIR'];
        if (directory != null) {
          await tester.runAsync(() async {
            await (FontLoader('Inter')..addFont(
                  rootBundle.load('assets/fonts/inter/InterVariable.ttf'),
                ))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          });
        }
        Future<void> checkAction(String name) async {
          final button = find.byKey(
            const ValueKey('profile-setup-primary-action'),
          );
          expect(button, findsOneWidget);
          final bounds = tester.getRect(button);
          expect(
            bounds.bottom,
            lessThanOrEqualTo(844 - tester.view.viewInsets.bottom),
          );
          expect(
            bounds.bottom,
            greaterThan(844 - tester.view.viewInsets.bottom - 70),
          );
          expect(bounds.height, greaterThanOrEqualTo(52));
          expect(bounds.left, greaterThanOrEqualTo(22));
          expect(bounds.right, lessThanOrEqualTo(width - 22));
          expect(
            tester.widget<Scaffold>(find.byType(Scaffold)).bottomNavigationBar,
            isNotNull,
          );
          expect(tester.takeException(), isNull);
          if (directory != null) {
            await tester.runAsync(() async {
              final boundary =
                  capture.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final rendered = await boundary.toImage(pixelRatio: 1);
              final bytes = await rendered.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory(directory).createSync(recursive: true);
              File(
                '$directory/$name-${width.toInt()}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              rendered.dispose();
            });
          }
        }

        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              RepaintBoundary(
                key: capture,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(fontFamily: 'Inter'),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: const ProfileSetupScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await checkAction('account-type');
            expect(
              tester
                  .widget<FilledButton>(
                    find.byKey(const ValueKey('profile-setup-primary-action')),
                  )
                  .onPressed,
              isNull,
            );
            await tester.ensureVisible(
              find.byKey(const ValueKey('account-type-guest')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('account-type-guest')));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Next'));
            await tester.pumpAndSettle();
            tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
            await tester.pumpAndSettle();
            await checkAction('contact');
            expect(find.text('Your Contact Number'), findsOneWidget);
            expect(find.text('+63 '), findsOneWidget);
            expect(find.text('9XX XXX XXXX'), findsOneWidget);
            await tester.enterText(find.byType(TextFormField), '123');
            await tester.pumpAndSettle();
            expect(
              find.text('Enter a valid Philippine mobile number.'),
              findsOneWidget,
            );
            await tester.pumpWidget(const SizedBox.shrink());
          },
          () => MockClient(
            (request) async => http.Response(jsonEncode(masters), 200),
          ),
        );
      },
    );
  }
}
