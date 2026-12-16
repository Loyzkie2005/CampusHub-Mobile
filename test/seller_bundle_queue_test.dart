import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/screens/seller_workspace_content.dart';
import 'package:campushub/module_app/services/seller_application_service.dart';
import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:campushub/module_app/widgets/seller/seller_bundle_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seller_home_layout_test.dart' show reviewFonts;
import 'seller_test_fixtures.dart';

Map<String, dynamic> queueRow(
  String id, {
  String source = 'admin',
  String status = 'pending',
}) => {
  ...sellerPairFixture(),
  'id': id,
  'source': source,
  'status': status,
  'revision': source == 'synthetic' ? 'isolated-demo-revision' : '',
  'can_create': !['declined', 'bundle_created'].contains(status),
  'sent_at': '2026-11-13T08:00:00+08:00',
  'explanation': <String, dynamic>{
    'together_count': 4,
    'order_count': 10,
    'strength': 'strong',
    'sample': source == 'synthetic',
  },
  'pricing': source == 'synthetic'
      ? null
      : <String, dynamic>{
          'regular': '150.00',
          'suggested': '135',
          'savings': '15.00',
          'percent': 10,
        },
};

Map<String, dynamic> queueData({bool tasks = true}) {
  final data = sellerWorkspaceFixture();
  (data['products'] as List).add({
    'id': 4,
    'name': 'Test Pencil',
    'category': 'School Supplies',
    'price': '5.00',
    'stock': 6,
    'approval_status': 'approved',
    'product_type': 'single',
  });
  data['recommendation_sections'] = <String, dynamic>{
    'admin': <String, dynamic>{
      'source': 'admin',
      'error': false,
      'rows': [
        if (tasks) queueRow('17'),
        if (tasks) queueRow('18', status: 'accepted'),
        {
          ...queueRow('19', status: 'declined'),
          'decline_reason': 'not_together',
        },
        queueRow('20', status: 'bundle_created'),
      ],
    },
    'live': <String, dynamic>{
      'source': 'live',
      'error': false,
      'rows': [
        if (tasks)
          {
            ...queueRow('21', source: 'live'),
            'origin': 'system',
            'products': [
              {'id': 1, 'name': 'Test Notebook', 'image_url': ''},
              {'id': 4, 'name': 'Test Pencil', 'image_url': ''},
            ],
          },
      ],
    },
    'synthetic': <String, dynamic>{
      'source': 'synthetic',
      'error': false,
      'rows': [queueRow('22', source: 'synthetic')],
    },
  };
  return data;
}

Future<void> mountQueue(
  WidgetTester tester,
  Map<String, dynamic> data, {
  bool preview = false,
  double width = 390,
  double scale = 1,
  bool dark = false,
  Future<void> Function(Map<String, dynamic>, String?)? decline,
  Future<void> Function(String)? retry,
  Set<String> loading = const {},
  GlobalKey? capture,
  ValueChanged<SellerDestination>? onNavigate,
  FutureOr<void> Function(Map<String, dynamic>)? onCreate,
}) async {
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final content = SellerWorkspaceContent(
    destination: preview
        ? SellerDestination.overview
        : SellerDestination.recommendations,
    data: data,
    sellerFirstName: 'Test',
    homeHighlightsOnly: preview,
    onNavigate: onNavigate ?? (_) {},
    onAddProduct: () {},
    onCreateBundle: onCreate ?? (_) {},
    onAcceptRecommendation: (_) async {},
    onDeclineRecommendation: decline ?? (_, _) async {},
    onDismissRecommendation: (_) async {},
    onRecommendationSource: retry,
    recommendationLoadingSources: loading,
    onReload: () {},
    onPeriod: (_) {},
    onOrdersPage: (_) {},
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        fontFamily: AppTypography.family,
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      builder: (context, child) => RepaintBoundary(
        key: capture,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: Scaffold(
        backgroundColor: Colors.white,
        body: preview
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: content,
              )
            : content,
      ),
    ),
  );
  if (loading.isEmpty) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> reach(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: .2);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('live fetch error is not a genuine empty state', (tester) async {
    for (final preview in [true, false]) {
      final data = queueData(tasks: false);
      ((data['recommendation_sections'] as Map)['live'] as Map)['error'] = true;
      await mountQueue(tester, data, preview: preview);
      expect(find.byKey(const ValueKey('bundle-retry-live')), findsOneWidget);
      expect(find.text('No Bundle Suggestions Yet'), findsNothing);
    }
  });

  testWidgets(
    'automatic recommendations need no admin action or duplicate card',
    (tester) async {
      final data = queueData(tasks: false);
      final sections = data['recommendation_sections'] as Map;
      (sections['live'] as Map)['rows'] = [
        {...queueRow('21', source: 'live'), 'origin': 'system'},
      ];
      await mountQueue(tester, data);
      expect(find.text('Needs your review'), findsNothing);
      expect(find.text('Create Bundle'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.byType(SellerBundleCard), findsOneWidget);
      (sections['admin'] as Map)['rows'] = [queueRow('17')];
      await mountQueue(tester, data);
      expect(find.byType(SellerBundleCard), findsOneWidget);
      expect(find.byKey(const ValueKey('bundle-card-live-21')), findsNothing);
    },
  );

  testWidgets(
    'overview and full queue ignore sample data even from an old server',
    (tester) async {
      for (final preview in [true, false]) {
        final data = queueData(tasks: false);
        await mountQueue(tester, data, preview: preview);
        expect(find.text('Sample Dataset'), findsNothing);
        expect(
          find.byKey(const ValueKey('seller-bundle-tab-sample')),
          findsNothing,
        );
        expect(find.byType(SellerBundleCard), findsNothing);
        expect(find.text('No Bundle Suggestions Yet'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('bundle-card-synthetic-22')),
          findsNothing,
        );
      }
      await mountQueue(tester, queueData());
      expect(find.text('Create Bundle'), findsWidgets);
      expect(find.text('Sample Dataset'), findsNothing);
      await reach(tester, find.text('How Bundle Suggestions Work'));
      await tester.tap(find.text('How Bundle Suggestions Work'));
      await tester.pumpAndSettle();
      expect(
        find.text('Recommendations from your real orders'),
        findsOneWidget,
      );
      expect(find.textContaining('sample', findRichText: true), findsNothing);
    },
  );

  testWidgets(
    'See All groups actionable tasks and keeps History collapsible without demo',
    (tester) async {
      await mountQueue(tester, queueData());
      final review = find.byKey(const ValueKey('bundle-group-review'));
      final ready = find.byKey(const ValueKey('bundle-group-ready'));
      expect(tester.getRect(review).top, lessThan(tester.getRect(ready).top));
      expect(find.byType(SellerBundleCard), findsNWidgets(3));
      expect(find.text('Sample Dataset'), findsNothing);
      final history = find.byKey(const ValueKey('bundle-group-history'));
      await reach(tester, history);
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.text('Declined · Not sold together'), findsOneWidget);
      await reach(tester, find.text('Bundle Created'));
      expect(find.text('Bundle Created'), findsOneWidget);
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.text('Declined · Not sold together'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'landscape cards show counts and full width actions without pricing or Why',
    (tester) async {
      await mountQueue(tester, queueData());
      expect(
        find.text('Bought together in 4 of 10 completed, paid baskets.'),
        findsOneWidget,
      );
      expect(
        find.text('Previously highlighted by Marketplace Admin.'),
        findsNWidgets(2),
      );
      expect(find.text('Earlier Recommendation'), findsNWidgets(2));
      expect(find.text('Suggested for You'), findsOneWidget);
      expect(find.byKey(const ValueKey('bundle-why-17')), findsNothing);
      expect(find.text('Why this bundle?'), findsNothing);
      expect(find.text('Strong pair'), findsNothing);
      expect(find.textContaining('₱'), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      final card = find.ancestor(
        of: find.byKey(const ValueKey('bundle-accept-17')),
        matching: find.byType(SellerBundleCard),
      );
      final photos = find.descendant(
        of: card,
        matching: find.byType(ClipRRect),
      );
      expect(photos, findsNWidgets(2));
      expect(
        tester.getSize(photos.first).width,
        closeTo(tester.getSize(photos.first).height, 0.5),
      );
      expect(tester.getSize(photos.first).width, greaterThan(42));
      expect(
        tester.getTopLeft(photos.first).dy,
        tester.getTopLeft(photos.last).dy,
      );
      expect(
        tester.getRect(find.text('Earlier Recommendation').first).top,
        greaterThan(tester.getRect(photos.last).bottom),
      );
      final decline = tester.getRect(
        find.byKey(const ValueKey('bundle-decline-17')),
      );
      final accept = tester.getRect(
        find.byKey(const ValueKey('bundle-accept-17')),
      );
      expect(decline.width, accept.width);
      expect(decline.height, 44);
      expect(accept.left - decline.right, 8);
      expect(
        decline.top,
        greaterThanOrEqualTo(tester.getRect(photos.first).bottom + 12),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('uncreatable pairs show the creation reason and disable Create', (
    tester,
  ) async {
    final data = queueData();
    final live =
        ((data['recommendation_sections'] as Map)['live'] as Map)['rows']
            as List;
    live[0] = <String, dynamic>{
      ...live[0] as Map,
      'can_create': false,
      'creation_reason': 'Restock this product first.',
    };
    await mountQueue(tester, data);
    await reach(tester, find.byKey(const ValueKey('bundle-create-21')));
    expect(find.text('Restock this product first.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('bundle-create-21')))
          .onPressed,
      isNull,
    );
    expect(
      find.text('Previously highlighted by Marketplace Admin.'),
      findsNWidgets(2),
    );
  });

  testWidgets(
    'decline requires a reason or explicit skip and blocks duplicate work while busy',
    (tester) async {
      final gate = Completer<void>();
      var calls = 0;
      String? reason;
      await mountQueue(
        tester,
        queueData(),
        decline: (_, value) async {
          calls++;
          reason = value;
          await gate.future;
        },
      );
      await tester.tap(find.byKey(const ValueKey('bundle-decline-17')));
      await tester.pumpAndSettle();
      final confirm = find.byKey(const ValueKey('bundle-decline-confirm-17'));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      for (final code in SellerBundleCard.declineReasons.keys) {
        expect(
          tester.getSize(find.byKey(ValueKey('bundle-reason-$code'))).height,
          greaterThanOrEqualTo(48),
        );
      }
      await tester.tap(
        find.byKey(const ValueKey('bundle-reason-not_together')),
      );
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pump();
      expect(calls, 1);
      expect(reason, 'not_together');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('bundle-skip-reason-17')),
            )
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Decline This Bundle?'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Decline This Bundle?'), findsNothing);
    },
  );

  testWidgets(
    'decline failure stays retryable, Cancel writes nothing, and Skip sends null',
    (tester) async {
      var calls = 0;
      var fail = true;
      String? chosen = 'unset';
      await mountQueue(
        tester,
        queueData(),
        decline: (_, value) async {
          calls++;
          chosen = value;
          if (fail) throw Exception('isolated failure');
        },
      );
      await tester.tap(find.byKey(const ValueKey('bundle-decline-17')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.byKey(const ValueKey('bundle-decline-17')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('bundle-skip-reason-17')));
      await tester.pumpAndSettle();
      expect(
        find.text('Unable to decline this bundle. Retry.'),
        findsOneWidget,
      );
      expect(find.text('Decline This Bundle?'), findsOneWidget);
      fail = false;
      await tester.tap(find.byKey(const ValueKey('bundle-skip-reason-17')));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(chosen, isNull);
      expect(find.text('Decline This Bundle?'), findsNothing);
    },
  );

  testWidgets(
    'empty queue teaches next steps, gates demo and keeps past decisions reachable',
    (tester) async {
      await mountQueue(tester, queueData(tasks: false));
      expect(
        find.byKey(const ValueKey('seller-bundle-suggestions-empty')),
        findsOneWidget,
      );
      expect(find.text('Customers order from your shop'), findsOneWidget);
      expect(find.byType(SellerBundleCard), findsNothing);
      expect(find.text('Sample Dataset'), findsNothing);
      expect(
        find.byKey(const ValueKey('seller-bundle-tab-sample')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('bundle-group-history')));
      await tester.pumpAndSettle();
      expect(find.text('Declined · Not sold together'), findsOneWidget);
    },
  );

  testWidgets(
    'owner filtering and source retries survive grouped presentation',
    (tester) async {
      final data = queueData();
      final sections = data['recommendation_sections'] as Map;
      (sections['admin'] as Map)['rows'] = [
        {
          ...queueRow('99'),
          'products': [
            {'id': 999, 'name': 'Foreign product'},
            {'id': 2, 'name': 'Test Pen'},
          ],
        },
      ];
      (sections['synthetic'] as Map)['error'] = true;
      String? retried;
      await mountQueue(tester, data, retry: (source) async => retried = source);
      expect(find.text('Foreign product'), findsNothing);
      expect(find.text('Needs your review'), findsNothing);
      expect(find.text('Ready to create'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('bundle-retry-synthetic')),
        findsNothing,
      );
      expect(retried, isNull);
      await mountQueue(tester, data, loading: {'admin', 'synthetic'});
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(SellerBundleCard), findsOneWidget);
    },
  );

  test('transport includes a reason only when supplied', () async {
    SharedPreferences.setMockInitialValues({
      'campushub_chat_token': 'isolated-token',
    });
    final sent = <Map>[];
    await http.runWithClient(
      () async {
        const service = SellerApplicationService();
        await service.recommendationAction(
          queueRow('17'),
          'decline',
          reason: 'not_together',
        );
        await service.recommendationAction(queueRow('18'), 'decline');
      },
      () => MockClient((request) async {
        sent.add(jsonDecode(request.body) as Map);
        return http.Response('{}', 200);
      }),
    );
    expect(sent.first['reason'], 'not_together');
    expect(sent.last.containsKey('reason'), isFalse);
  });

  for (final (width, scale, dark) in [
    (375.0, 1.0, false),
    (375.0, 1.0, true),
    (280.0, 2.0, false),
    (414.0, 1.3, false),
  ]) {
    testWidgets('queue fits $width at $scale text, dark=$dark', (tester) async {
      await reviewFonts(tester);
      final capture = GlobalKey();
      await mountQueue(
        tester,
        queueData(),
        width: width,
        scale: scale,
        dark: dark,
        capture: capture,
      );
      expect(tester.takeException(), isNull);
      final directory = Platform.environment['BUNDLE_QUEUE_REVIEW_DIR'];
      if (directory != null) {
        await tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final rendered = await boundary.toImage(pixelRatio: 1.5);
          final bytes = await rendered.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final file = File('$directory/queue-$width-$scale-$dark.png');
          file.parent.createSync(recursive: true);
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
          rendered.dispose();
        });
      }
      await reach(tester, find.byKey(const ValueKey('bundle-create-21')));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'optional capture of explanations, decline sheet, History and sample-only demo',
    (tester) async {
      final directory = Platform.environment['BUNDLE_QUEUE_REVIEW_DIR'];
      if (directory == null) return;
      await reviewFonts(tester);
      for (final width in [375.0, 280.0]) {
        final scale = width == 280 ? 2.0 : 1.0;
        final capture = GlobalKey();
        Future<void> save(String state) => tester.runAsync(() async {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final rendered = await boundary.toImage(pixelRatio: 1.5);
          final bytes = await rendered.toByteData(
            format: ui.ImageByteFormat.png,
          );
          File(
            '$directory/$state-$width.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          rendered.dispose();
        });
        await mountQueue(
          tester,
          queueData(),
          width: width,
          scale: scale,
          capture: capture,
        );
        await save('landscape');
        await reach(tester, find.byKey(const ValueKey('bundle-decline-17')));
        await tester.tap(find.byKey(const ValueKey('bundle-decline-17')));
        await tester.pumpAndSettle();
        await save('decline-sheet');
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await reach(tester, find.byKey(const ValueKey('bundle-group-history')));
        await tester.tap(find.byKey(const ValueKey('bundle-group-history')));
        await tester.pumpAndSettle();
        await reach(tester, find.textContaining('Declined').last);
        await save('history');
        await mountQueue(
          tester,
          queueData(tasks: false),
          width: width,
          scale: scale,
          capture: capture,
        );
        await reach(tester, find.text('No Bundle Suggestions Yet'));
        await save('live-empty');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );
}
