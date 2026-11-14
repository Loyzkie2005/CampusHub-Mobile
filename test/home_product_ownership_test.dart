import 'dart:convert';

import 'package:campushub/module_app/models/product_item.dart';
import 'package:campushub/module_app/screens/dashboard_screen.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_fixtures.dart';

class _BuyerAccess extends SellerApplicationService {
  @override
  Future<Map<String, dynamic>> status([String? ignoredLegacyId]) async => {
    'is_approved_seller': false,
  };
}

ProductItem product({String? sellerRef = 'mobile:7', int stock = 20}) =>
    ProductItem(
      'Fixture product',
      '\u20b150.00',
      Icons.shopping_bag_outlined,
      Colors.white,
      id: 71,
      seller: 'Fixture seller',
      sellerRef: sellerRef,
      stock: stock,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/InterVariable.ttf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (viewerRef, sellerRef, stock, own, cart) in [
    ('mobile:7', 'mobile:7', 20, true, false),
    ('mobile:8', 'mobile:7', 20, false, true),
    (null, 'mobile:7', 20, false, true),
    ('mobile:7', 'admin:7', 20, false, true),
    ('mobile:7', null, 20, false, true),
    ('mobile:7', 'mobile:7', 0, true, false),
    ('mobile:8', 'mobile:7', 0, false, false),
  ]) {
    testWidgets('preview ownership $viewerRef / $sellerRef / stock $stock', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MarketplacePreviewCard(
                product: product(sellerRef: sellerRef, stock: stock),
                viewerRef: viewerRef,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Your product'), own ? findsOneWidget : findsNothing);
      expect(
        find.byKey(const ValueKey('product-own-71')),
        own ? findsOneWidget : findsNothing,
      );
      expect(
        find.byTooltip('Add to cart'),
        cart ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dashboard passes ownership to Home and Marketplace cards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 7,
        'first_name': 'Ana',
        'full_name': 'Ana Test',
        'user_type': 'student',
        'profile_completed': true,
      }),
    });
    final owned = product();
    final other = product(sellerRef: 'mobile:8');
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: DashboardScreen(
              sellerService: _BuyerAccess(),
              serviceCatalog: HomeTestCatalog()..rows = [],
              loadHomeProducts: () async => [
                owned,
                other,
                product(sellerRef: 'mobile:9'),
              ],
              loadHomeFacilities: homeFacilities,
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Home Marketplace preview leaves out the viewer's own product.
        expect(find.text('Your product'), findsNothing);
        expect(find.text('Fixture seller'), findsNWidgets(2));
        expect(find.byTooltip('Add to cart'), findsNWidgets(2));
        await tester.tap(find.byKey(const ValueKey('navbar-item-1')));
        await tester.pumpAndSettle();
        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Recently Added'), findsNothing);
        expect(find.text('Recommended For You'), findsNothing);
        final cards = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_LargeProductCard',
        );
        // "Hide my products" is on by default: only the other seller's card.
        expect(cards, findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('marketplace-category-filter')),
        );
        await tester.pumpAndSettle();
        // The larger sheet controls can push the switch below the fold.
        await tester.ensureVisible(
          find.byKey(const ValueKey('marketplace-filter-hide-own')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('marketplace-filter-hide-own')),
        );
        await tester.tap(
          find.byKey(const ValueKey('marketplace-filter-apply')),
        );
        await tester.pumpAndSettle();
        expect(cards, findsNWidgets(2));
        expect(find.text('Your product'), findsWidgets);
        final ownedCard = cards.first;
        final otherCard = cards.at(1);
        expect(
          find.descendant(of: ownedCard, matching: find.text('Your product')),
          findsOneWidget,
        );
        // Own card: the chip replaces the seller name. Other card: the full
        // seller name in ink.
        expect(
          find.descendant(of: ownedCard, matching: find.text('Fixture seller')),
          findsNothing,
        );
        final otherSeller = find.descendant(
          of: otherCard,
          matching: find.text('Fixture seller'),
        );
        expect(
          tester.widget<Text>(otherSeller).style!.color,
          HomeAppColors.ink,
        );
        expect(
          find.descendant(
            of: ownedCard,
            matching: find.byIcon(Iconsax.bag_2_copy),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: otherCard,
            matching: find.byIcon(Iconsax.bag_2_copy),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      () => MockClient((request) async {
        if (request.url.path == '/api/products/approved/') {
          return http.Response(
            jsonEncode({
              'products': [
                for (final reference in ['mobile:7', 'mobile:8'])
                  {
                    'id': reference == 'mobile:7' ? 71 : 72,
                    'name': 'Fixture product $reference',
                    'price': '50.00',
                    'stock': 20,
                    'seller_ref': reference,
                    'seller': 'Fixture seller',
                  },
              ],
            }),
            200,
          );
        }
        return http.Response('{"products":[]}', 200);
      }),
    );
  });
}
