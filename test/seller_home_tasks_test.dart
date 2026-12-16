import 'dart:io';
import 'dart:ui' as ui;

import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/navigation/seller_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seller_home_layout_test.dart' show content, show, reach, reviewFonts;
import 'seller_test_fixtures.dart';

// Isolated presentation fixtures; actual sales calculations are tested in Django.
Map<String, dynamic> taskData() {
  final data = sellerWorkspaceFixture();
  data['analytics'] = Map<String, dynamic>.from(data['analytics'] as Map);
  data['overview'] = <String, dynamic>{
    'completed_orders': 99,
    'pending_orders': 3,
    'ready_orders': 1,
    'oldest_pending_days': 4,
    'stock_alerts': 2,
  };
  (data['analytics'] as Map).addAll(<String, dynamic>{
    'revenue': '1250.00',
    'completed_orders': 8,
    'cancelled_orders': 1,
    'trend_badge': <String, dynamic>{
      'visible': true,
      'label': '+25%',
      'direction': 'up',
      'performance': 'positive',
      'comparison_text': 'vs previous 30 days',
      'previous_revenue': '1000.00',
    },
  });
  return data;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final todo = find.byKey(const ValueKey('seller-home-todo'));
  final badge = find.byKey(const ValueKey('seller-sales-trend-badge'));

  testWidgets(
    'To do uses current counts and preserves Orders/Inventory routes',
    (tester) async {
      SellerDestination? opened;
      await show(
        tester,
        content(taskData(), onNavigate: (value) => opened = value),
      );
      expect(
        tester.getRect(todo).bottom,
        lessThan(tester.getRect(find.text('Sales Overview')).top),
      );
      for (final (title, subtitle, count, destination, color) in [
        (
          'Start Preparing',
          'Oldest waiting 4 days',
          '3',
          SellerDestination.orders,
          HomeAppColors.gold,
        ),
        (
          'Ready for Pickup',
          'Waiting for the customer',
          '1',
          SellerDestination.orders,
          HomeAppColors.navy,
        ),
        (
          'Low or Out of Stock',
          'Restock to keep selling',
          '2',
          SellerDestination.inventory,
          HomeAppColors.gold,
        ),
      ]) {
        expect(
          find.descendant(of: todo, matching: find.text(subtitle)),
          findsOneWidget,
        );
        final countText = find.descendant(of: todo, matching: find.text(count));
        final pill = find
            .ancestor(of: countText, matching: find.byType(Container))
            .first;
        expect(
          (tester.widget<Container>(pill).decoration as BoxDecoration).color,
          color,
        );
        final target = find.descendant(of: todo, matching: find.text(title));
        await tester.tap(target);
        expect(opened, destination);
      }
      final completedCard = find
          .ancestor(
            of: find.text('Completed').first,
            matching: find.byType(InkWell),
          )
          .first;
      expect(
        find.descendant(of: completedCard, matching: find.text('8')),
        findsOneWidget,
      );
      expect(find.text('99'), findsNothing);
      expect(find.text('Total Orders'), findsNothing);
      expect(find.text('All-time order counts'), findsNothing);
      expect(find.text('Last 30 Days'), findsNothing);
      expect(
        find.text('vs previous 30 days · completed and paid orders'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'To do hides zero queues, uses singular days, and handles an empty seller',
    (tester) async {
      final data = taskData();
      (data['overview'] as Map).addAll(<String, dynamic>{
        'pending_orders': 1,
        'oldest_pending_days': 1,
        'ready_orders': 0,
        'stock_alerts': 0,
      });
      await show(tester, content(data));
      expect(find.text('Oldest waiting 1 day'), findsOneWidget);
      expect(find.text('Ready for Pickup'), findsNothing);
      expect(find.text('Low or Out of Stock'), findsNothing);
      (data['overview'] as Map)['pending_orders'] = 0;
      (data['analytics'] as Map).addAll(<String, dynamic>{
        'revenue': '0.00',
        'completed_orders': 0,
        'cancelled_orders': 0,
        'trend_badge': <String, dynamic>{'visible': false},
      });
      await show(tester, content(data));
      expect(find.text("You're All Caught Up"), findsOneWidget);
      expect(
        tester.widget<Text>(find.text("You're All Caught Up")).style?.color,
        const Color(0xFF085041),
      );
      expect(
        find.descendant(of: todo, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(badge, findsNothing);
      expect(find.text('₱0.00'), findsOneWidget);
      expect(
        find.text('No completed paid sales in this period.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final (label, direction, performance, icon, foreground, background) in [
    (
      '+25%',
      'up',
      'positive',
      Icons.trending_up,
      HomeAppColors.trendPositive,
      HomeAppColors.trendPositiveBg,
    ),
    (
      '−12.5%',
      'down',
      'negative',
      Icons.trending_down,
      HomeAppColors.trendNegative,
      HomeAppColors.trendNegativeBg,
    ),
    (
      'New',
      'up',
      'positive',
      Icons.trending_up,
      HomeAppColors.trendPositive,
      HomeAppColors.trendPositiveBg,
    ),
    (
      '0%',
      'neutral',
      'neutral',
      Icons.trending_flat,
      HomeAppColors.trendNeutral,
      HomeAppColors.trendNeutralBg,
    ),
  ]) {
    testWidgets(
      'sales badge $label uses performance colors and spoken comparison',
      (tester) async {
        await reviewFonts(tester);
        final semantics = tester.ensureSemantics();
        final data = taskData();
        ((data['analytics'] as Map)['trend_badge'] as Map).addAll(
          <String, dynamic>{
            'label': label,
            'direction': direction,
            'performance': performance,
          },
        );
        await show(tester, content(data));
        expect(
          (tester.widget<Container>(badge).decoration as BoxDecoration).color,
          background,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: badge, matching: find.text(label)),
              )
              .style!
              .color,
          foreground,
        );
        expect(
          find.descendant(of: badge, matching: find.byIcon(icon)),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Sales $label vs previous 30 days'),
          findsOneWidget,
        );
        expect(
          find.text('vs previous 30 days · completed and paid orders'),
          findsOneWidget,
        );
        expect(
          tester.getRect(badge).left,
          greaterThan(tester.getRect(find.text('₱1,250.00')).right),
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }

  testWidgets('older responses omit the badge and retain the period caption', (
    tester,
  ) async {
    final data = taskData();
    (data['analytics'] as Map).remove('trend_badge');
    await show(tester, content(data));
    expect(badge, findsNothing);
    expect(
      find.text('Last 30 Days · Completed and paid orders'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale, dark) in [
    (350.0, 1.0, false),
    (350.0, 1.0, true),
    (280.0, 2.0, false),
    (320.0, 2.0, true),
  ]) {
    testWidgets('sales and To do fit $width / $scale / dark=$dark', (
      tester,
    ) async {
      await reviewFonts(tester);
      final capture = GlobalKey();
      await show(
        tester,
        content(taskData()),
        width: width,
        height: 1000,
        scale: scale,
        brightness: dark ? Brightness.dark : Brightness.light,
        capture: capture,
      );
      final banner = find.byKey(const ValueKey('seller-total-sales-banner'));
      if (scale == 2) {
        expect(
          tester.getRect(badge).top,
          greaterThanOrEqualTo(tester.getRect(find.text('₱1,250.00')).bottom),
        );
      }
      expect(
        tester.getRect(badge).right,
        lessThanOrEqualTo(tester.getRect(banner).right - 18),
      );
      expect(tester.takeException(), isNull);
      final directory = Platform.environment['SELLER_TASKS_REVIEW_DIR'];
      if (directory != null) {
        for (final (section, target) in [('todo', todo), ('sales', banner)]) {
          await reach(tester, target);
          await tester.runAsync(() async {
            final boundary =
                capture.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final rendered = await boundary.toImage(pixelRatio: 1.5);
            final bytes = await rendered.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File('$directory/$section-$width-$scale-$dark.png');
            file.parent.createSync(recursive: true);
            file.writeAsBytesSync(bytes!.buffer.asUint8List());
            rendered.dispose();
          });
        }
      }
    });
  }
}
