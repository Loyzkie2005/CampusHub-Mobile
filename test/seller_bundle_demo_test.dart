import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/widgets/product_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seller_home_layout_test.dart' as layout;

class _RealNetwork extends HttpOverrides {}

void main() {
  testWidgets('synthetic states use the compact empty row and source Retry', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    for (final state in [
      'not_generated',
      'no_qualifying_pairs',
      'disabled',
      'error',
    ]) {
      final data = layout.layoutData(orders: 0);
      data['recommendations'] = {
        'source': 'synthetic',
        'status': state,
        'rows': [],
        'error': state == 'error',
      };
      await layout.show(tester, layout.content(data));
      expect(find.text('No suggestions yet.'), findsOneWidget);
      expect(find.byIcon(LucideIcons.package), findsOneWidget);
      expect(
        find.byKey(const ValueKey('bundle-retry-synthetic')),
        state == 'error' ? findsOneWidget : findsNothing,
      );
      expect(find.text('Synthetic Demo (Testing Only)'), findsNothing);
      expect(find.text('Try Sample Bundle'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
  final base = Platform.environment['SELLER_DEMO_API_URL'];
  final token = Platform.environment['SELLER_DEMO_TOKEN'];
  testWidgets(
    'actual authenticated Django CSV response renders one disclosed demo pair',
    (tester) async {
      final uri = Uri.parse(base!);
      expect(['127.0.0.1', 'localhost'], contains(uri.host));
      SharedPreferences.setMockInitialValues({'campushub_chat_token': token!});
      ApiConfig.recordWorkingBaseUrl(base);
      late Map<String, dynamic> demo;
      await tester.runAsync(() async {
        await HttpOverrides.runZoned(
          () async {
            const service = SellerApplicationService();
            demo = await service.recommendations('synthetic');
            expect(demo['status'], 'ready');
            expect(demo['source'], 'synthetic');
            expect((demo['rows'] as List).length, greaterThan(1));
            final live = await service.recommendations('live');
            expect(live['source'], 'live');
            expect(
              (live['rows'] as List).any((row) => row['source'] == 'synthetic'),
              isFalse,
            );
            final first = Map<String, dynamic>.from(
              (demo['rows'] as List).first,
            );
            if (first['can_create'] == false) {
              await expectLater(
                service.recommendationAction(first, 'validate'),
                throwsA(
                  isA<SellerApplicationException>().having(
                    (error) => error.statusCode,
                    'unmapped demo remains blocked',
                    409,
                  ),
                ),
              );
            }
          },
          createHttpClient: (context) =>
              _RealNetwork().createHttpClient(context),
        );
      });
      final data = layout.layoutData(orders: 0);
      data['recommendations'] = demo;
      final capture = GlobalKey();
      await layout.reviewFonts(tester);
      await layout.show(tester, layout.content(data), capture: capture);
      final rows = demo['rows'] as List;
      final card = find.byKey(
        ValueKey('bundle-card-synthetic-${(rows.first as Map)['id']}'),
      );
      await layout.reach(tester, card);
      final pair = (rows.first as Map)['products'] as List;
      expect(find.text(pair.first['name']).hitTestable(), findsOneWidget);
      expect(find.text(pair.last['name']).hitTestable(), findsOneWidget);
      expect(find.text('Sample Dataset'), findsOneWidget);
      expect(find.textContaining('example orders'), findsOneWidget);
      expect(find.text('Hide'), findsNothing);
      expect(find.textContaining('Not for sale'), findsNothing);
      final thumbnails = tester.widgetList<ProductImage>(
        find.descendant(of: card, matching: find.byType(ProductImage)),
      );
      expect(thumbnails, hasLength(2));
      expect(thumbnails.every((image) => image.fallbackAsset == null), isTrue);
      expect(find.text('Create Bundle'), findsNothing);
      expect(tester.takeException(), isNull);
      final output = Platform.environment['SELLER_DEMO_CAPTURE'];
      if (output != null) {
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.5);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(output).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
    skip: base == null || token == null,
  );
}
