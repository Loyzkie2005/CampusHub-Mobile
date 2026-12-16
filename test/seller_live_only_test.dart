import 'package:campushub/module_app/services/demo_bundle_store.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/screens/seller_demo_bundle_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'retired demo store never reads or writes old simulated records',
    () async {
      const store = DemoBundleStore(1);
      SharedPreferences.setMockInitialValues({
        store.storageKey: '[{"id":"old-demo"}]',
      });
      expect(await store.list(), isEmpty);
      expect(await store.find({'source': 'synthetic'}), isNull);
      expect(DemoBundleStore.validPair({'source': 'synthetic'}), isFalse);
      await expectLater(
        store.save(
          pair: {'source': 'synthetic'},
          name: 'Demo',
          quantities: [1, 1],
          price: '20',
        ),
        throwsUnsupportedError,
      );
      expect(
        (await SharedPreferences.getInstance()).getString(store.storageKey),
        '[{"id":"old-demo"}]',
      );
    },
  );
  test('mobile service refuses synthetic source before transport', () async {
    const api = SellerApplicationService();
    await expectLater(
      api.recommendations('synthetic'),
      throwsA(isA<SellerApplicationException>()),
    );
    await expectLater(
      api.recommendationAction({'source': 'synthetic'}, 'validate'),
      throwsA(isA<SellerApplicationException>()),
    );
  });
  testWidgets(
    'retired route cannot display simulated product or create button',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SellerDemoBundlePage(
            pair: {'source': 'synthetic', 'name': 'Demo product'},
            store: DemoBundleStore(1),
          ),
        ),
      );
      expect(
        find.text('Only real-order suggestions are available.'),
        findsOneWidget,
      );
      expect(find.text('Demo product'), findsNothing);
      expect(find.text('Create Bundle'), findsNothing);
    },
  );
}
