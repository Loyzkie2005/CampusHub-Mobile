import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/screens/seller_application_form.dart';
import 'package:campushub/module_app/screens/seller_application_page.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:flutter/material.dart';
import 'package:campushub/module_app/widgets/common/success_burst.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final userData = <String, dynamic>{
    'id': 1,
    'username': 'ana',
    'student_id': '2026001234',
    'first_name': 'Ana',
    'last_name': 'Student',
    'full_name': 'Ana Student',
    'email': 'ana@example.com',
    'user_type': 'student',
    'role': 'User',
    'contact_number': '09171234567',
    'profile_completed': true,
    'program_id': 1,
    'program': 'BSIT',
  };
  final applicant = {...userData, 'user_id': 1};
  Map<String, dynamic> state(
    String status, [
    Map<String, dynamic>? application,
  ]) => {
    'status': status,
    'is_approved_seller': status == 'approved',
    'applicant': applicant,
    'seller_request': application,
    'categories': [
      'Meals',
      'Snacks',
      'Desserts',
      'Beverages',
      'School Supplies',
      'Books and Reviewers',
      'Clothing and Merch',
      'Accessories',
      'Others',
    ],
    'programs': [
      {'id': 1, 'code': 'BSIT', 'name': 'Information Technology'},
    ],
    'majors': [],
    'supporting_document_required': false,
  };
  Map<String, dynamic> saved(String status) => {
    'id': 4,
    'status': status,
    'category': 'Snacks',
    'contact_number': '09171234567',
    'course_section': '2A',
    'message': 'Campus snacks',
    'revision_notes': 'Describe which snacks.',
    'rejection_reason': 'Ineligible category.',
    'application_data': {
      ...applicant,
      'products_intended': 'Baked snacks',
      'confirmations': {'accuracy': true, 'rules': true, 'approval': true},
    },
  };
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode(userData),
      'campushub_chat_token': 'test-login-token',
    }),
  );
  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Profile starts an unsubmitted draft and submits only after review and terms',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var posts = 0;
      var status = 'none';
      final captureKey = GlobalKey();
      final captureDir = Platform.environment['SELLER_REVIEW_DIR'];
      Future<void> capture(String name) async {
        if (captureDir == null) return;
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary =
              captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final shot = await boundary.toImage(pixelRatio: 2);
          final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
          Directory(captureDir).createSync(recursive: true);
          File(
            '$captureDir/$name.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          shot.dispose();
        });
      }

      if (captureDir != null) {
        await tester.runAsync(() async {
          await (FontLoader('Inter')..addFont(
                rootBundle.load('assets/fonts/inter/InterVariable.ttf'),
              ))
              .load();
          await (FontLoader('Montserrat')..addFont(
                rootBundle.load(
                  'assets/fonts/Montserrat-VariableFont_wght.ttf',
                ),
              ))
              .load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
        });
      }
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            RepaintBoundary(
              key: captureKey,
              child: const MaterialApp(home: Scaffold(body: ProfilePage())),
            ),
          );
          await tester.pumpAndSettle();
          await tap(tester, 'Apply to Sell');
          expect(find.text('Before you apply'), findsOneWidget);
          expect(
            find.text('Upload any required verification document'),
            findsNothing,
          );
          expect(
            tester
                .widget<Scaffold>(
                  find.descendant(
                    of: find.byType(SellerApplicationPage),
                    matching: find.byType(Scaffold),
                  ),
                )
                .backgroundColor,
            Colors.white,
          );
          await capture('seller-introduction');
          await tap(tester, 'Start Application');
          expect(find.text('Applicant Information'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('seller-upload-document')),
            findsNothing,
          );
          expect(find.textContaining('Proof of enrollment'), findsNothing);
          void expectWhiteApplication() {
            expect(
              tester
                  .widget<Scaffold>(
                    find.descendant(
                      of: find.byType(SellerApplicationForm),
                      matching: find.byType(Scaffold),
                    ),
                  )
                  .backgroundColor,
              Colors.white,
            );
          }

          expectWhiteApplication();
          for (final label in [
            'Full Name *',
            'Student ID / User ID *',
            'Program *',
            'Email Address *',
          ]) {
            final input = find.descendant(
              of: find.byKey(ValueKey('seller-$label')),
              matching: find.byType(TextField),
            );
            final field = tester.widget<TextField>(input);
            expect(field.readOnly, isTrue);
            expect(field.decoration!.fillColor, Colors.white);
          }
          final section = tester.widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('seller-Year & Section')),
              matching: find.byType(TextField),
            ),
          );
          expect(section.readOnly, isFalse);
          expect(section.decoration!.fillColor, Colors.white);
          expect(section.decoration!.hintText, 'Enter year & section');
          expect(section.decoration!.hintStyle!.color, const Color(0xFF515568));
          expect(section.decoration!.counterText, '');
          expect(section.maxLength, 120);
          final contact = tester.widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('seller-Contact Number *')),
              matching: find.byType(TextField),
            ),
          );
          expect(contact.maxLength, 30);
          expect(contact.decoration!.counterText, '');
          expect(find.text('0/120'), findsNothing);
          expect(find.text('11/30'), findsNothing);
          expect(find.text('Application not approved'), findsNothing);
          expect(find.text('Rejected'), findsNothing);
          expect(find.text('2026001234'), findsOneWidget);
          await capture('seller-applicant');
          await tester.enterText(
            find.byKey(const ValueKey('seller-Year & Section')),
            '2A',
          );
          await tap(tester, 'Continue');
          expect(posts, 0);
          expectWhiteApplication();
          expect(find.text('Selling Information'), findsOneWidget);
          await tester.enterText(
            find.byKey(const ValueKey('seller-Products Intended to Sell *')),
            'Baked snacks',
          );
          await tap(tester, 'Continue');
          expectWhiteApplication();
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Terms'), findsNothing);
          expect(
            find.byKey(const ValueKey('seller-term-approval')),
            findsNothing,
          );
          final submit = find.ancestor(
            of: find.text('Submit Application'),
            matching: find.byType(FilledButton),
          );
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          expect(posts, 0);
          for (final key in ['accuracy', 'rules']) {
            final checkbox = find.byKey(ValueKey('seller-term-$key'));
            await tester.ensureVisible(checkbox);
            await tester.tap(checkbox);
            await tester.pumpAndSettle();
          }
          expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
          expectWhiteApplication();
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Year & Section'), findsOneWidget);
          expect(find.text('Product Categories'), findsNothing);
          expect(find.text('Previously Declared Categories'), findsNothing);
          expect(find.text('Supporting Requirement'), findsNothing);
          expect(find.textContaining('Proof of enrollment'), findsNothing);
          expect(find.text('Baked snacks'), findsOneWidget);
          expect(posts, 0);
          expect(find.text('Edit Application'), findsNothing);
          Future<void> editSection(int step) async {
            final action = find.byKey(ValueKey('seller-review-edit-$step'));
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            await tester.tap(action);
            await tester.pumpAndSettle();
            expect(find.text('Save Changes'), findsOneWidget);
          }

          await editSection(1);
          expect(find.text('Selling Information'), findsOneWidget);
          expect(find.text('Applicant Information'), findsOneWidget);
          expect(find.text('Review Application'), findsOneWidget);
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          final intended = find.byKey(
            const ValueKey('seller-Products Intended to Sell *'),
          );
          await tester.ensureVisible(intended);
          await tester.enterText(intended, '');
          await tap(tester, 'Save Changes');
          expect(
            find.text('Please enter the products you intend to sell.'),
            findsOneWidget,
          );
          await tester.enterText(intended, 'Baked snacks and shirts');
          await tap(tester, 'Save Changes');
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Baked snacks and shirts'), findsOneWidget);
          await editSection(0);
          expect(find.text('Applicant Information'), findsOneWidget);
          await tap(tester, 'Save Changes');
          expect(find.text('Review Application'), findsOneWidget);
          final terms = find.byKey(const ValueKey('seller-term-rules'));
          await tester.ensureVisible(terms);
          await tester.tap(terms);
          await tester.pumpAndSettle();
          expect(tester.widget<FilledButton>(submit).onPressed, isNull);
          await tester.tap(terms);
          await tester.pumpAndSettle();
          expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
          expect(find.text('Review Application'), findsOneWidget);
          expect(posts, 0);
          await capture('seller-review');
          await tap(tester, 'Submit Application');
          expect(posts, 1);
          expectWhiteApplication();
          expect(find.text('Application Submitted'), findsOneWidget);
          expect(find.text('Status: Pending Review'), findsOneWidget);
          expect(find.text('What happens next?'), findsOneWidget);
          final burst = find.byType(SuccessBurst);
          expect(burst, findsOneWidget);
          expect(
            tester.widget<SuccessBurst>(burst).assetPath,
            SuccessBurst.asset,
          );
          expect(tester.getSize(burst), const Size(112, 112));
          final animation = tester.widget<LottieBuilder>(
            find.descendant(of: burst, matching: find.byType(LottieBuilder)),
          );
          expect(animation.repeat, isFalse);
          await capture('seller-submitted');
          await tap(tester, 'View Application');
          expect(find.text('Baked snacks'), findsOneWidget);
          expect(find.byType(SuccessBurst), findsNothing);
          for (final step in [0, 1, 2]) {
            expect(
              find.byKey(ValueKey('seller-review-edit-$step')),
              findsNothing,
            );
          }
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer test-login-token');
          expect(
            request.url.queryParameters.containsKey('student_id'),
            isFalse,
          );
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode(
                state(status, status == 'none' ? null : saved(status)),
              ),
              200,
            );
          }
          posts++;
          final body = jsonDecode(request.body) as Map;
          expect(body.containsKey('student_id'), isFalse);
          expect(body.containsKey('supporting_document'), isFalse);
          expect(body['course_section'], '2A');
          expect(body.containsKey('category'), isFalse);
          expect(body.containsKey('categories'), isFalse);
          expect(body['products_intended'], 'Baked snacks and shirts');
          expect(body['confirmations'], {
            'accuracy': true,
            'rules': true,
            'approval': true,
          });
          status = 'pending';
          return http.Response(
            jsonEncode({'seller_request': saved(status)}),
            201,
          );
        }),
      );
    },
  );

  for (final status in [
    'pending',
    'approved',
    'suspended',
    'rejected',
    'needs_revision',
  ]) {
    testWidgets('$status is displayed only from a saved server application', (
      tester,
    ) async {
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: SellerApplicationForm(user: AuthUser.fromJson(userData)),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Submit Application'), findsNothing);
          expect(find.byType(TextFormField), findsNothing);
          expect(find.byType(SuccessBurst), findsNothing);
          if (status == 'needs_revision') {
            expect(find.text('Describe which snacks.'), findsOneWidget);
            await tap(tester, 'Edit Application');
            expect(find.text('Applicant Information'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async =>
              http.Response(jsonEncode(state(status, saved(status))), 200),
        ),
      );
    });
  }

  for (final size in const [
    Size(280, 720),
    Size(320, 844),
    Size(375, 812),
    Size(390, 844),
    Size(768, 1024),
    Size(844, 390),
  ]) {
    testWidgets('Pending application result fits $size and keeps actions fixed', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(size.width == 320 ? 2 : 1),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: SellerApplicationForm(user: AuthUser.fromJson(userData)),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Pending Review'), findsOneWidget);
          expect(find.byType(SuccessBurst), findsNothing);
          final actions = find.byKey(const ValueKey('seller-result-actions'));
          final bounds = tester.getRect(actions);
          expect(bounds.width, lessThanOrEqualTo(480));
          expect(bounds.bottom, lessThanOrEqualTo(size.height));
          await tester.ensureVisible(
            find.text(
              'Once approved, you can access seller features and list products.',
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.getRect(actions), bounds);
          await tap(tester, 'View Application');
          expect(find.text('Baked snacks'), findsOneWidget);
          await tap(tester, 'Back');
          expect(find.text('Pending Review'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (_) async => http.Response(
            jsonEncode(state('pending', saved('pending'))),
            200,
          ),
        ),
      );
    });
  }

  testWidgets('approved Profile has no seller dashboard or application entry', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: ProfilePage())),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('profile-apply-to-sell')),
          findsNothing,
        );
        expect(find.text('Seller Dashboard'), findsNothing);
        expect(find.text('Apply to Sell'), findsNothing);
        expect(tester.takeException(), isNull);
      },
      () => MockClient(
        (request) async => http.Response(
          jsonEncode(state('approved', saved('approved'))),
          200,
        ),
      ),
    );
  });

  test('Submission transport failure never retries POST', () async {
    var posts = 0;
    await http.runWithClient(
      () async {
        await expectLater(
          const SellerApplicationService().submit({'category': 'Snacks'}),
          throwsA(isA<SellerApplicationException>()),
        );
        expect(posts, 1);
      },
      () => MockClient((request) async {
        posts++;
        throw http.ClientException('offline');
      }),
    );
  });

  testWidgets(
    'returning to the retained Profile tab refreshes approval status',
    (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      var status = 'pending';
      var homeRefreshes = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ValueListenableBuilder<bool>(
                  valueListenable: active,
                  builder: (_, value, _) => ProfilePage(
                    active: value,
                    onSellerAccessChanged: () async {
                      homeRefreshes++;
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Pending Review'), findsOneWidget);
          active.value = false;
          await tester.pumpAndSettle();
          status = 'approved';
          active.value = true;
          await tester.pumpAndSettle();
          expect(find.text('Seller Dashboard'), findsNothing);
          expect(find.text('Apply to Sell'), findsNothing);
          expect(homeRefreshes, 1);
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async =>
              http.Response(jsonEncode(state(status, saved(status))), 200),
        ),
      );
    },
  );
  testWidgets('failed status does not become a rejected application', (
    tester,
  ) async {
    var reads = 0;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: SellerApplicationForm(user: AuthUser.fromJson(userData)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rejected'), findsNothing);
        expect(find.text('Submit Application'), findsNothing);
        await tap(tester, 'Check Application Status');
        expect(find.text('Applicant Information'), findsOneWidget);
        expect(reads, 2);
      },
      () => MockClient((request) async {
        reads++;
        return http.Response(
          jsonEncode(
            reads == 1 ? {'error': 'Unable to load status.'} : state('none'),
          ),
          reads == 1 ? 503 : 200,
        );
      }),
    );
  });

  for (final (size, scale) in [
    (const Size(280, 720), 1.0),
    (const Size(320, 844), 2.0),
    (const Size(375, 812), 1.0),
    (const Size(390, 844), 1.0),
    (const Size(768, 1024), 1.3),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('Seller introduction and applicant form fit $size/$scale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: SellerApplicationPage(onStart: () => starts++),
        ),
      );
      await tester.pumpAndSettle();
      expect(starts, 0);
      expect(find.text('Become a CampusHub Seller'), findsOneWidget);
      expect(find.text('Before you apply'), findsOneWidget);
      expect(find.text('Application Review'), findsOneWidget);
      expect(find.byIcon(Icons.storefront_outlined), findsNothing);
      expect(find.textContaining('proof of enrollment'), findsNothing);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        Colors.white,
      );
      for (var i = 0; i < 3; i++) {
        final requirement = find.byKey(ValueKey('seller-intro-requirement-$i'));
        expect(requirement, findsOneWidget);
        expect(
          find.descendant(of: requirement, matching: find.text('${i + 1}.')),
          findsOneWidget,
        );
      }
      final description = tester.widget<Text>(
        find.text(
          'Apply to list and manage your products in the campus marketplace.',
        ),
      );
      expect(description.style!.fontFamily, 'Inter');
      expect(description.style!.color, const Color(0xFF515568));
      final button = find.byKey(const ValueKey('start-seller-application'));
      final buttonRect = tester.getRect(button);
      expect(buttonRect.height, greaterThanOrEqualTo(48));
      expect(buttonRect.width, lessThanOrEqualTo(600));
      expect(buttonRect.bottom, lessThanOrEqualTo(size.height));
      await tester.ensureVisible(find.text('Application Review'));
      await tester.pumpAndSettle();
      expect(tester.getRect(button), buttonRect);
      await tap(tester, 'Start Application');
      expect(starts, 1);
      expect(tester.takeException(), isNull);
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: SellerApplicationForm(user: AuthUser.fromJson(userData)),
            ),
          );
          await tester.pumpAndSettle();
          final year = find.byKey(const ValueKey('seller-Year & Section'));
          final field = tester.widget<TextField>(
            find.descendant(of: year, matching: find.byType(TextField)),
          );
          expect(field.style!.fontFamily, 'Inter');
          final editable = tester.widget<EditableText>(
            find.descendant(of: year, matching: find.byType(EditableText)),
          );
          expect(editable.cursorColor, const Color(0xFF1A1851));
          // Flutter only exposes the selection highlight on a focused field.
          final selectionTheme = Theme.of(
            tester.element(
              find.descendant(of: year, matching: find.byType(TextField)),
            ),
          ).textSelectionTheme;
          expect(selectionTheme.selectionHandleColor, const Color(0xFF1A1851));
          expect(field.style!.fontSize, 16);
          expect(field.decoration!.hintStyle!.fontSize, 14);
          expect(
            field.decoration!.contentPadding,
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          );
          expect(field.decoration!.fillColor, Colors.white);
          expect(field.decoration!.counterText, '');
          expect(tester.getSize(year).height, greaterThanOrEqualTo(48));
          await tester.ensureVisible(year);
          await tester.enterText(year, List.filled(125, 'A').join());
          await tester.pumpAndSettle();
          final focusedEditable = tester.widget<EditableText>(
            find.descendant(of: year, matching: find.byType(EditableText)),
          );
          expect(focusedEditable.focusNode.hasFocus, isTrue);
          expect(focusedEditable.selectionColor, const Color(0x331A1851));
          expect(field.controller!.text.length, 120);
          expect(find.text('120/120'), findsNothing);
          final contact = find.byKey(const ValueKey('seller-Contact Number *'));
          await tester.ensureVisible(contact);
          await tester.enterText(contact, '');
          await tap(tester, 'Continue');
          expect(find.text('Complete contact number.'), findsOneWidget);
          await tester.ensureVisible(contact);
          await tester.enterText(contact, List.filled(35, '9').join());
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<TextField>(
                  find.descendant(
                    of: contact,
                    matching: find.byType(TextField),
                  ),
                )
                .controller!
                .text
                .length,
            30,
          );
          expect(find.text('30/30'), findsNothing);
          await tester.enterText(contact, '09171234567');
          final timeline = find.byKey(
            const ValueKey('seller-application-timeline'),
          );
          expect(timeline, findsOneWidget);
          expect(
            find.descendant(of: timeline, matching: find.text('Applicant')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('product-step-timeline')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('booking-completed-step-0')),
            findsNothing,
          );
          await tap(tester, 'Continue');
          expect(find.text('Selling Information'), findsOneWidget);
          expect(find.text('Select product categories'), findsNothing);
          expect(find.byType(CheckboxListTile), findsNothing);
          expect(
            find.byKey(const ValueKey('seller-product-categories')),
            findsNothing,
          );
          final products = find.byKey(
            const ValueKey('seller-Products Intended to Sell *'),
          );
          final reason = find.byKey(
            const ValueKey('seller-Reason for Selling (Optional)'),
          );
          for (final key in [products, reason]) {
            final input = tester.widget<TextField>(
              find.descendant(of: key, matching: find.byType(TextField)),
            );
            expect(input.maxLength, 3000);
            expect(input.maxLines, 3);
            expect(input.decoration!.counterText, '');
          }
          final productInput = tester.widget<TextField>(
            find.descendant(of: products, matching: find.byType(TextField)),
          );
          expect(
            productInput.decoration!.hintText,
            'Enter the products you plan to sell',
          );
          await tester.ensureVisible(products);
          await tester.enterText(products, '   ');
          await tap(tester, 'Continue');
          expect(
            find.text('Please enter the products you intend to sell.'),
            findsOneWidget,
          );
          await tester.ensureVisible(products);
          await tester.enterText(products, 'Rice meals and shirts');
          await tester.pumpAndSettle();
          expect(find.text('0/3000'), findsNothing);
          final completed = find.byKey(
            const ValueKey('booking-completed-step-0'),
          );
          await tester.ensureVisible(completed);
          await tester.tap(completed);
          await tester.pumpAndSettle();
          expect(find.text('Applicant Information'), findsOneWidget);
          await tap(tester, 'Continue');
          expect(
            find.byKey(const ValueKey('seller-product-categories')),
            findsNothing,
          );
          expect(
            tester.widget<TextFormField>(products).controller!.text,
            'Rice meals and shirts',
          );
          await tap(tester, 'Continue');
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Terms'), findsNothing);
          expect(
            find.byKey(const ValueKey('seller-term-approval')),
            findsNothing,
          );
          final editSelling = find.byKey(
            const ValueKey('seller-review-edit-1'),
          );
          await tester.ensureVisible(editSelling);
          await tester.pumpAndSettle();
          await tester.tap(editSelling);
          await tester.pumpAndSettle();
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Applicant Information'), findsOneWidget);
          await tester.ensureVisible(products);
          await tester.enterText(products, 'Rice meals and accessories');
          await tap(tester, 'Save Changes');
          expect(find.text('Rice meals and accessories'), findsOneWidget);
          expect(find.text('Review Application'), findsOneWidget);
          final heading = find.text('Declaration and Agreement');
          final note = find.byKey(const ValueKey('seller-approval-note'));
          expect(tester.widget<Text>(note).style!.height, 1.6);
          expect(tester.widget<Text>(note).style!.fontSize, 13);
          for (final key in ['accuracy', 'rules']) {
            final row = find.byKey(ValueKey('seller-term-$key'));
            final indicator = find.byKey(
              ValueKey('seller-term-indicator-$key'),
            );
            final label = find.byKey(ValueKey('seller-term-label-$key'));
            final checkbox = find.descendant(
              of: row,
              matching: find.byType(Checkbox),
            );
            await tester.ensureVisible(label);
            await tester.pumpAndSettle();
            final indicatorBounds = tester.getRect(indicator);
            final labelBounds = tester.getRect(label);
            expect(
              indicatorBounds.left,
              closeTo(tester.getRect(heading).left, 0.1),
            );
            expect(labelBounds.left - indicatorBounds.right, closeTo(12, 0.1));
            final lineHeight =
                MediaQuery.textScalerOf(tester.element(label)).scale(14) * 1.45;
            expect(
              indicatorBounds.top - labelBounds.top,
              closeTo(((lineHeight - 20) / 2).clamp(0.0, double.infinity), 0.1),
            );
            expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
            expect(
              tester.widget<Checkbox>(checkbox).shape,
              isA<CircleBorder>(),
            );
            expect(tester.widget<Semantics>(row).properties.checked, isFalse);
            // Tap the label, not just the indicator: the entire row is interactive.
            await tester.tap(label);
            await tester.pumpAndSettle();
            expect(tester.widget<Checkbox>(checkbox).value, isTrue);
            expect(tester.widget<Semantics>(row).properties.checked, isTrue);
            await tester.ensureVisible(indicator);
            // The decorative checkbox delegates pointer handling to the row.
            await tester.tapAt(tester.getCenter(indicator));
            await tester.pumpAndSettle();
            expect(tester.widget<Checkbox>(checkbox).value, isFalse);
          }
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async => http.Response(jsonEncode(state('none')), 200),
        ),
      );
    });
  }

  for (final scenario in ['profile', 'cached', 'saved', 'saved-empty']) {
    testWidgets(
      'Year & Section $scenario default and draft edits survive refresh',
      (tester) async {
        final revision = scenario.startsWith('saved');
        final response = state(
          revision ? 'needs_revision' : 'none',
          revision
              ? {
                  ...saved('needs_revision'),
                  'course_section': scenario == 'saved-empty' ? '' : '2A',
                }
              : null,
        );
        if (scenario != 'cached') {
          response['applicant'] = {...applicant, 'year_section': '4A'};
        }
        final expected = switch (scenario) {
          'profile' => '4A',
          'cached' => '3B',
          'saved' => '2A',
          _ => '',
        };
        var reads = 0;
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              MaterialApp(
                home: SellerApplicationForm(
                  user: AuthUser.fromJson({...userData, 'year_section': '3B'}),
                ),
              ),
            );
            await tester.pumpAndSettle();
            if (revision) await tap(tester, 'Edit Application');
            final year = find.byKey(const ValueKey('seller-Year & Section'));
            String text() => tester
                .widget<TextField>(
                  find.descendant(of: year, matching: find.byType(TextField)),
                )
                .controller!
                .text;
            expect(text(), expected);
            await tester.ensureVisible(year);
            await tester.enterText(year, '5C');
            await tester.pumpAndSettle();
            await tap(tester, 'Continue');
            await tap(tester, 'Back');
            expect(text(), '5C');
            for (final edit in ['5C', '']) {
              await tester.ensureVisible(year);
              await tester.enterText(year, edit);
              await tester.pumpAndSettle();
              final previousReads = reads;
              tester.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.inactive,
              );
              tester.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.resumed,
              );
              await tester.pumpAndSettle();
              expect(reads, greaterThan(previousReads));
              expect(text(), edit);
            }
            expect(tester.takeException(), isNull);
          },
          () => MockClient((request) async {
            reads++;
            return http.Response(jsonEncode(response), 200);
          }),
        );
      },
    );
  }

  testWidgets(
    'Revision with a historical document submits without replacing or deleting it',
    (tester) async {
      Map<String, dynamic>? postedBody;
      final historical = {
        ...saved('needs_revision'),
        'has_supporting_document': true,
        'supporting_document_name': 'historical-cor.png',
      };
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(
              home: SellerApplicationForm(user: AuthUser.fromJson(userData)),
            ),
          );
          await tester.pumpAndSettle();
          await tap(tester, 'Edit Application');
          expect(find.text('Applicant Information'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('seller-upload-document')),
            findsNothing,
          );
          expect(find.textContaining('Proof of enrollment'), findsNothing);
          await tap(tester, 'Continue');
          expect(find.text('Selling Information'), findsOneWidget);
          await tap(tester, 'Continue');
          for (final key in ['accuracy', 'rules']) {
            final checkbox = find.byKey(ValueKey('seller-term-$key'));
            await tester.ensureVisible(checkbox);
            await tester.tap(checkbox);
            await tester.pumpAndSettle();
          }
          expect(find.text('Review Application'), findsOneWidget);
          expect(find.text('Supporting Requirement'), findsNothing);
          expect(find.textContaining('Proof of enrollment'), findsNothing);
          await tap(tester, 'Resubmit Application');
          expect(postedBody, isNotNull);
          expect(postedBody!.containsKey('supporting_document'), isFalse);
          expect(postedBody!.containsKey('categories'), isFalse);
          expect(postedBody!.containsKey('category'), isFalse);
          expect(postedBody!['products_intended'], 'Baked snacks');
          expect(find.text('Application Submitted'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode(state('needs_revision', historical)),
              200,
            );
          }
          postedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'seller_request': {...historical, 'status': 'pending'},
            }),
            200,
          );
        }),
      );
    },
  );
}
