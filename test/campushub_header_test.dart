import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/widgets/common/menu_icon.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/navigation/campushub_brand.dart';
import 'package:campushub/module_app/widgets/navigation/campushub_header.dart';
import 'package:campushub/module_app/widgets/navigation/drawer_page_scaffold.dart';
import 'package:campushub/module_app/widgets/navigation/header_profile_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';

void main() {
  setUpAll(() async {
    for (final (family, asset) in [
      ('SugarPie', 'assets/fonts/Sugar-Pie-W00-Regular.ttf'),
      ('Inter', 'assets/fonts/inter/InterVariable.ttf'),
      ('Montserrat', 'assets/fonts/Montserrat-VariableFont_wght.ttf'),
      (
        'packages/lucide_icons/Lucide',
        'packages/lucide_icons/assets/lucide.ttf',
      ),
      (
        'packages/iconsax_flutter/FlutterIconsax',
        'packages/iconsax_flutter/fonts/FlutterIconsax.ttf',
      ),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  for (final navy in [true, false]) {
    for (final width in [280.0, 320.0, 360.0, 414.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'shared ${navy ? 'brand' : 'page'} header fits $width at $scale',
          (tester) async {
            tester.view.physicalSize = Size(width, 300);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final capture = GlobalKey();
            await tester.pumpWidget(
              MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: RepaintBoundary(
                  key: capture,
                  child: Scaffold(
                    backgroundColor: navy ? HomeAppColors.navy : Colors.white,
                    body: CampusHubHeader(
                      onNavy: navy,
                      title: 'My Purchases',
                      user: AuthUser.fromJson({
                        'full_name': 'A very long authenticated name',
                      }),
                      onMenu: () {},
                      onProfile: () {},
                      onNotifications: () {},
                      onSearch: navy ? null : () {},
                      avatarKey: const ValueKey('test-avatar'),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final menu = find.byKey(const ValueKey('drawer-menu-button'));
            expect(tester.getSize(menu), const Size(48, 48));
            final icon = tester.widget<MenuIcon>(find.byType(MenuIcon));
            expect(icon.size, 24);
            expect(icon.color, navy ? Colors.white : HomeAppColors.navy);
            final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
            expect(
              (svg.bytesLoader as SvgAssetLoader).assetName,
              'assets/icons/menu.svg',
            );
            expect(
              svg.colorFilter,
              ColorFilter.mode(icon.color, BlendMode.srcIn),
            );
            expect(find.text('A very long authenticated name'), findsNothing);
            expect(find.text('Welcome Back,'), findsNothing);
            expect(find.byType(HeaderProfileButton), findsNothing);
            expect(find.byKey(const ValueKey('test-avatar')), findsNothing);
            expect(
              find.byKey(const ValueKey('header-profile-outline')),
              findsNothing,
            );
            expect(find.byTooltip('Open profile'), findsNothing);
            final bell = find.ancestor(
              of: find.byTooltip('Notifications'),
              matching: find.byType(IconButton),
            );
            expect(tester.getSize(bell), const Size(48, 48));
            expect(
              tester.widget<Icon>(find.byIcon(Iconsax.notification_copy)).color,
              navy ? Colors.white : HomeAppColors.navy,
            );
            if (navy) {
              final brand = find.byType(CampusHubBrand);
              expect(
                tester.getRect(brand).left - tester.getRect(menu).right,
                8,
              );
              expect(
                tester.getRect(brand).right,
                lessThan(tester.getRect(bell).left),
              );
              final logo = tester.widget<Image>(
                find.byKey(const ValueKey('home-brand-logo')),
              );
              expect(
                (logo.image as AssetImage).assetName,
                'assets/img/logo_dark.png',
              );
              final wordmark = tester.widget<Text>(
                find.byKey(const ValueKey('home-brand-wordmark')),
              );
              expect(wordmark.style!.fontFamily, 'SugarPie');
              expect(wordmark.style!.fontSize, 24);
              final spans = (wordmark.textSpan! as TextSpan).children!
                  .cast<TextSpan>();
              expect(spans.map((span) => span.text).join(), 'CampusHub');
              expect(spans.first.style!.color, Colors.white);
              expect(spans.last.style!.color, const Color(0xFFFCB316));
            } else {
              expect(find.byType(CampusHubBrand), findsNothing);
              if (width == 360 && scale == 1) {
                expect(
                  tester
                      .renderObject<RenderParagraph>(find.text('My Purchases'))
                      .didExceedMaxLines,
                  isFalse,
                );
              }
              expect(
                tester.widget<Text>(find.text('My Purchases')).style,
                CampusHubHeader.titleStyle,
              );
              expect(find.byTooltip('Search'), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
            final directory =
                Platform.environment['HEADER_OPTION_B_RENDER_DIR'];
            if (directory != null && width == 360 && scale == 1) {
              await tester.runAsync(() async {
                final boundary =
                    capture.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary;
                final image = await boundary.toImage(pixelRatio: 2);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                Directory(directory).createSync(recursive: true);
                File(
                  '$directory/${navy ? 'home' : 'drawer'}-360.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          },
        );
      }
    }
  }

  for (final role in ['student', 'faculty', 'guest', 'approved seller']) {
    testWidgets('$role menu and avatar remain separate actions', (
      tester,
    ) async {
      var profiles = 0;
      final shell = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            key: shell,
            drawer: const Drawer(child: Text('Existing drawer')),
            body: CampusHubHeader(
              user: AuthUser.fromJson({
                'full_name': 'Actual person',
                'user_type': role == 'approved seller' ? 'student' : role,
                'is_approved_seller': role == 'approved seller',
              }),
              onMenu: () => shell.currentState!.openDrawer(),
              onProfile: () => profiles++,
              onNotifications: () {},
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      expect(shell.currentState!.isDrawerOpen, isTrue);
      expect(profiles, 0);
      expect(find.byTooltip('Open profile'), findsNothing);
      expect(find.byType(HeaderProfileButton), findsNothing);
      shell.currentState!.closeDrawer();
      await tester.pumpAndSettle();
      expect(shell.currentState!.isDrawerOpen, isFalse);
    });
  }

  testWidgets('inner white page has Lucide Back and no menu', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            appBar: DrawerPageScaffold.appBar(
              context,
              user: null,
              title: 'My Bookings',
              onProfile: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(LucideIcons.chevronLeft), findsOneWidget);
    expect(find.byType(MenuIcon), findsNothing);
    expect(find.byTooltip('Back'), findsOneWidget);
  });
}
