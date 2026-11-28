import 'dart:convert';
import 'dart:io';

import 'package:campushub/module_app/widgets/add_to_cart_feedback.dart';
import 'package:campushub/module_app/widgets/cart_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons/lucide_icons.dart';

const _navy = Color(0xFF1A1851);
final _content = find.byKey(const ValueKey('add-to-cart-feedback'));
final _dim = find.byKey(const ValueKey('add-to-cart-dim'));

/// A scrollable page with buttons, to prove the overlay never blocks it.
Future<void> _pumpHost(
  WidgetTester tester, {
  List<int>? taps,
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => ListView(
            key: const ValueKey('host-list'),
            children: [
              TextButton(
                key: const ValueKey('host-add'),
                onPressed: () {
                  taps?.add(1);
                  AddToCartFeedback.show(context);
                },
                child: const Text('Add'),
              ),
              TextButton(
                key: const ValueKey('host-fail'),
                onPressed: () =>
                    AddToCartFeedback.show(context, success: false),
                child: const Text('Fail'),
              ),
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('Row $i')),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('success: navy dim, 160px animation, white text, ~1.9s', (
    tester,
  ) async {
    await _pumpHost(tester);
    await tester.tap(find.byKey(const ValueKey('host-add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Full-screen navy at 60%, no card.
    expect(tester.getRect(_dim), const Rect.fromLTWH(0, 0, 800, 600));
    expect(tester.widget<ColoredBox>(_dim).color, _navy.withValues(alpha: .6));
    expect(
      find.descendant(of: _dim, matching: find.byType(DecoratedBox)),
      findsNothing,
    );
    final lottie = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
    expect(lottie.repeat, isFalse);
    expect(lottie.width, 160);
    expect(tester.getCenter(_content), const Offset(400, 300));
    final text = tester.widget<Text>(find.text('Added to cart'));
    expect(text.style!.fontSize, 19);
    expect(text.style!.fontWeight, FontWeight.w600);
    expect(text.style!.color, Colors.white);
    expect(find.byIcon(LucideIcons.alertCircle), findsNothing);
    // Visible until ~1.9s, then fades out by itself.
    await tester.pump(const Duration(milliseconds: 1600));
    expect(_dim, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200)); // 1.95s: fading
    await tester.pump(const Duration(milliseconds: 250));
    expect(_dim, findsNothing);
  });

  testWidgets('taps and scrolling go through while it shows', (tester) async {
    final taps = <int>[];
    await _pumpHost(tester, taps: taps);
    await tester.tap(find.byKey(const ValueKey('host-add')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_dim, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-add')));
    expect(taps, hasLength(2));
    await tester.dragFrom(const Offset(400, 300), const Offset(0, -300));
    await tester.pump();
    expect(find.text('Row 0'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('two quick adds: one overlay, animation restarts', (
    tester,
  ) async {
    await _pumpHost(tester);
    await tester.tap(find.byKey(const ValueKey('host-add')));
    await tester.pump(); // first frame starts the animation clock
    await tester.pump(const Duration(milliseconds: 1200));
    final controller = tester
        .widget<LottieBuilder>(find.byType(LottieBuilder))
        .controller!;
    expect(controller.value, greaterThan(.3));
    await tester.tap(find.byKey(const ValueKey('host-add')));
    await tester.pump();
    expect(_dim, findsOneWidget);
    expect(controller.value, lessThan(.05));
    // Still visible past the first add's end time (1.2s + 1.5s > 1.9s).
    await tester.pump(const Duration(milliseconds: 1500));
    expect(_dim, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500)); // timer ends
    await tester.pump(const Duration(milliseconds: 250)); // fade-out
    expect(_dim, findsNothing);
  });

  testWidgets('failure: white alert and text on the same dim, no Lottie', (
    tester,
  ) async {
    await _pumpHost(tester);
    await tester.tap(find.byKey(const ValueKey('host-fail')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_dim, findsOneWidget);
    expect(find.byType(LottieBuilder), findsNothing);
    final icon = tester.widget<Icon>(find.byIcon(LucideIcons.alertCircle));
    expect(icon.size, 64);
    expect(icon.color, Colors.white);
    expect(
      tester.widget<Text>(find.text("Couldn't add to cart")).style!.color,
      Colors.white,
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_dim, findsNothing);
  });

  testWidgets('reduced motion: check frame held 1.2s, then fades', (
    tester,
  ) async {
    await _pumpHost(tester, reduceMotion: true);
    await tester.tap(find.byKey(const ValueKey('host-add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final controller = tester
        .widget<LottieBuilder>(find.byType(LottieBuilder))
        .controller!;
    // Frame 72 of 75: the check layer ends at frame 74.
    expect(controller.value, closeTo(72 / 75, 1e-9));
    await tester.pump(const Duration(milliseconds: 900));
    expect(_dim, findsOneWidget);
    await tester.pumpAndSettle();
    expect(_dim, findsNothing);
  });

  testWidgets('cart badge bounces when the count goes up', (tester) async {
    Widget badge(int count) => MaterialApp(
      home: Center(
        child: CartBadgeBounce(
          count: count,
          child: const SizedBox.square(dimension: 18),
        ),
      ),
    );
    double scale() => tester
        .widget<ScaleTransition>(
          find.descendant(
            of: find.byType(CartBadgeBounce),
            matching: find.byType(ScaleTransition),
          ),
        )
        .scale
        .value;
    await tester.pumpWidget(badge(0));
    await tester.pumpWidget(badge(1));
    await tester.pump(const Duration(milliseconds: 117));
    expect(scale(), greaterThan(1.2));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), 1);
    await tester.pumpWidget(badge(0));
    await tester.pump(const Duration(milliseconds: 117));
    expect(scale(), 1);
  });

  test('animation colors: gold circle + navy check, white cart', () {
    final data =
        jsonDecode(
              File('assets/animations/add_to_cart.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    List<dynamic> fillOf(String layerName) {
      final layer = (data['layers'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((l) => l['nm'] == layerName);
      List<dynamic>? search(List<dynamic> shapes) {
        for (final shape in shapes.cast<Map<String, dynamic>>()) {
          if (shape['ty'] == 'fl') return (shape['c'] as Map)['k'] as List;
          if (shape['ty'] == 'gr') {
            final found = search(shape['it'] as List);
            if (found != null) return found;
          }
        }
        return null;
      }

      return search(layer['shapes'] as List)!;
    }

    const gold = [0.9882, 0.702, 0.0824];
    const navy = [0.102, 0.0941, 0.3176];
    expect(fillOf('Circle BG 2'), gold);
    expect(fillOf('Check mask'), gold);
    expect(fillOf('check-outline Outlines'), navy);
    expect(fillOf('Circle BG'), gold); // first gold circle unchanged
    expect(fillOf('shopping-cart-outline Outlines'), [1, 1, 1]);
    final raw = File('assets/animations/add_to_cart.json').readAsStringSync();
    expect(raw, isNot(contains('0.898,0.2235,0.2078'))); // red is gone
  });
}
