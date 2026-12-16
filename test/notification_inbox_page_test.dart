import 'dart:convert';
import 'package:campushub/module_app/screens/notification_inbox_page.dart';
import 'package:campushub/module_app/screens/profile_details_pages.dart';
import 'package:campushub/module_app/widgets/notification_permission_sheet.dart';
import 'package:campushub/module_app/services/notification_inbox_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server {
  bool fail = false;
  int calls = 0;
  final Set<int> read = {};
  final List<int> ids = [2, 1];
  late final api = NotificationInboxApi(
    client: MockClient((request) async {
      calls++;
      expect(request.headers['authorization'], 'Bearer isolated-token');
      if (fail) return http.Response('{}', 503);
      if (request.method == 'POST') {
        final data = jsonDecode(request.body) as Map;
        if (data['action'] == 'read') {
          read.add(data['id'] as int);
        } else {
          read.addAll(ids.where((id) => id <= (data['through'] as int)));
        }
        return http.Response('{"ok":true}', 200);
      }
      final unread = request.url.queryParameters['unread'] == '1';
      return http.Response(
        jsonEncode({
          'recipient_id': 1,
          'unread_count': ids.where((id) => !read.contains(id)).length,
          'latest_id': ids.isEmpty ? 0 : ids.first,
          'next_before': null,
          'notifications': [
            for (final id in ids)
              if (!unread || !read.contains(id))
                {
                  'id': id,
                  'kind': 'order_completed',
                  'target_id': '$id',
                  'title': 'Order $id completed',
                  'body': 'Your order has been completed successfully.',
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                  'read': read.contains(id),
                },
          ],
        }),
        200,
      );
    }),
  );
}

void main() {
  setUp(() {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        'id': 1,
        'username': 'isolated-owner',
      }),
      'campushub_chat_token': 'isolated-token',
    });
  });
  tearDown(() async {
    Get.reset();
  });

  testWidgets(
    'full-width right-to-left route, reverse close, real data and read filter',
    (tester) async {
      final server = _Server();
      final tapped = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  notificationInboxRoute(
                    NotificationInboxPage(
                      api: server.api,
                      openDestination: (_, session, notice) async {
                        await session.verify();
                        tapped.add(notice.id);
                      },
                    ),
                  ),
                ),
                child: const Text('Open inbox'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open inbox'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final during = tester.getTopLeft(find.byType(NotificationInboxPage));
      expect(during.dx, greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(NotificationInboxPage)).dx, 0);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Order 2 completed'), findsOneWidget);
      expect(find.text('Unread (2)'), findsOneWidget);
      await tester.tap(find.text('Order 2 completed'));
      await tester.pumpAndSettle();
      expect(tapped, [2]);
      expect(server.read, {2});
      await tester.tap(find.text('Unread (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Order 2 completed'), findsNothing);
      expect(find.text('Order 1 completed'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('notifications-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark all as read'));
      await tester.pumpAndSettle();
      expect(server.read, {1, 2});
      expect(find.text('No unread notifications'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        tester.getTopLeft(find.byType(NotificationInboxPage)).dx,
        greaterThan(0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open inbox'), findsOneWidget);
    },
  );

  for (final size in [
    const Size(320, 640),
    const Size(360, 640),
    const Size(375, 812),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(844, 390),
  ]) {
    testWidgets('responsive inbox ${size.width} x ${size.height}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final server = _Server();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(
                size.width == 320 || size.height == 390 ? 2 : 1,
              ),
            ),
            child: NotificationInboxPage(api: server.api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Order 2 completed'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('error retry and genuine empty state', (tester) async {
    final server = _Server()..fail = true;
    await tester.pumpWidget(
      MaterialApp(home: NotificationInboxPage(api: server.api)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No notifications yet'), findsNothing);
    server.fail = false;
    server.ids.clear();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session changes hide prior account history', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: NotificationInboxPage(api: server.api)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Order 2 completed'), findsOneWidget);
    SharedPreferences.setMockInitialValues({});
    // Refresh uses the original captured session, and must reject it.
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('Order 2 completed'), findsNothing);
  });

  testWidgets('Account Settings retains actual device permission controls', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileAppSettingsPage()));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('Push notifications'), findsOneWidget);
    await tester.tap(find.text('Push notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPermissionSheet), findsOneWidget);
    expect(find.text('Order Updates'), findsNothing);
    expect(find.text('Chat Messages'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'buyer order navigation opens only the matching authenticated order',
    (tester) async {
      final server = _Server();
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            MaterialApp(home: NotificationInboxPage(api: server.api)),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Order 2 completed'));
          await tester.pumpAndSettle();
          expect(find.byType(OrderDetailsPage), findsOneWidget);
          expect(
            tester
                .widget<OrderDetailsPage>(find.byType(OrderDetailsPage))
                .order['id'],
            2,
          );
        },
        () => MockClient((request) async {
          expect(request.url.path, '/api/orders/');
          expect(request.headers['authorization'], 'Bearer isolated-token');
          return http.Response(
            jsonEncode({
              'orders': [
                {
                  'id': 2,
                  'buyer_user_id': 1,
                  'product_name': 'Owned purchase',
                  'quantity': 1,
                  'total_price': '20.00',
                  'status': 'completed',
                },
                {
                  'id': 1,
                  'buyer_user_id': 99,
                  'product_name': 'Foreign purchase',
                  'quantity': 1,
                  'total_price': '20.00',
                  'status': 'completed',
                },
              ],
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets('foreign order target does not open private detail', (
    tester,
  ) async {
    final server = _Server();
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(home: NotificationInboxPage(api: server.api)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Order 2 completed'));
        await tester.pumpAndSettle();
        expect(find.byType(OrderDetailsPage), findsNothing);
        expect(find.text('This order is no longer available.'), findsOneWidget);
      },
      () => MockClient((request) async {
        return http.Response(
          jsonEncode({
            'orders': [
              {
                'id': 2,
                'buyer_user_id': 99,
                'product_name': 'Foreign purchase',
                'quantity': 1,
                'total_price': '20.00',
                'status': 'completed',
              },
            ],
          }),
          200,
        );
      }),
    );
  });

  testWidgets('product notifications render thumbnail and fallback safely', (
    tester,
  ) async {
    final api = NotificationInboxApi(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'recipient_id': 1,
            'unread_count': 1,
            'latest_id': 11,
            'next_before': null,
            'notifications': [
              {
                'id': 11,
                'kind': 'order_new',
                'target_id': '11',
                'title': 'New Order',
                'body': 'Kent ordered Suman x1.',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'read': false,
                'image_url': '/media/products/suman.jpg',
              },
              {
                'id': 10,
                'kind': 'seller_application_approved',
                'target_id': '10',
                'title': 'Seller Access Approved',
                'body': 'You can now sell products.',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'read': true,
                'image_url': null,
              },
            ],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: NotificationInboxPage(api: api)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('notification-thumb-11')), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-thumb-10')), findsNothing);
    expect(find.byIcon(Icons.storefront_outlined), findsOneWidget);

    final parsed = InboxNotice.fromJson({
      'id': 11,
      'kind': 'order_new',
      'target_id': '11',
      'title': 'New Order',
      'body': 'Kent ordered Suman x1.',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'read': false,
      'image_url': '/media/products/suman.jpg',
    });
    expect(parsed.imageUrl, endsWith('/media/products/suman.jpg'));
  });

  testWidgets('category pill filters and relative timestamps work cleanly', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final api = NotificationInboxApi(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'recipient_id': 1,
            'unread_count': 1,
            'latest_id': 21,
            'next_before': null,
            'notifications': [
              {
                'id': 21,
                'kind': 'order_new',
                'target_id': '21',
                'title': 'New Order',
                'body': 'Kent ordered Biko x1.',
                'created_at': now.subtract(const Duration(minutes: 5)).toIso8601String(),
                'read': false,
                'image_url': null,
              },
              {
                'id': 20,
                'kind': 'booking_approved',
                'target_id': 'B-20',
                'title': 'Booking Approved',
                'body': 'Covered Court reserved.',
                'created_at': now.toIso8601String(),
                'read': true,
                'image_url': null,
              },
            ],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: NotificationInboxPage(api: api)));
    await tester.pumpAndSettle();

    expect(find.text('5m ago'), findsOneWidget);
    expect(find.text('Just now'), findsOneWidget);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('New order · Biko ×1'), findsOneWidget);
    expect(find.text('Ordered by Kent'), findsOneWidget);
    expect(find.text('Booking Approved'), findsNothing);

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('Booking Approved'), findsOneWidget);
    expect(find.text('New order · Biko ×1'), findsNothing);
  });

  testWidgets('swipe and long-press delete remove notifications cleanly', (
    tester,
  ) async {
    final deleted = <int>[];
    final api = NotificationInboxApi(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map;
          if (body['action'] == 'delete') {
            deleted.add(body['id'] as int);
          }
          return http.Response('{"ok":true,"unread_count":0}', 200);
        }
        return http.Response(
          jsonEncode({
            'recipient_id': 1,
            'unread_count': 1,
            'latest_id': 31,
            'next_before': null,
            'notifications': [
              {
                'id': 31,
                'kind': 'order_new',
                'target_id': '31',
                'title': 'New order · Suman ×1',
                'body': 'Ordered by Kent',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'read': false,
                'image_url': null,
              },
              {
                'id': 30,
                'kind': 'booking_approved',
                'target_id': 'B-30',
                'title': 'Covered Court approved',
                'body': 'Tap to view your reservation.',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'read': true,
                'image_url': null,
              },
            ],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: NotificationInboxPage(api: api)));
    await tester.pumpAndSettle();

    // Swipe left to delete unread notification 31
    await tester.drag(
      find.byKey(const ValueKey('notification-swipe-31')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(deleted, [31]);
    expect(find.text('New order · Suman ×1'), findsNothing);
    expect(find.text('Unread (0)'), findsOneWidget);

    // Long-press to delete read notification 30 via action sheet
    await tester.longPress(find.byKey(const ValueKey('notification-30')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete notification'));
    await tester.pumpAndSettle();
    expect(deleted, [31, 30]);
    expect(find.text('Covered Court approved'), findsNothing);
    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('3-dot menu opens selection mode for bulk delete', (
    tester,
  ) async {
    final ids = <int>[41, 40];
    final deletedMany = <int>[];
    final api = NotificationInboxApi(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map;
          if (body['action'] == 'delete_many') {
            final batch = (body['ids'] as List).cast<int>();
            deletedMany.addAll(batch);
            ids.removeWhere(batch.contains);
          }
          return http.Response('{"ok":true,"unread_count":0}', 200);
        }
        return http.Response(
          jsonEncode({
            'recipient_id': 1,
            'unread_count': ids.length,
            'latest_id': ids.isEmpty ? 0 : ids.first,
            'next_before': null,
            'notifications': [
              for (final id in ids)
                {
                  'id': id,
                  'kind': 'order_new',
                  'target_id': '$id',
                  'title': 'New order · Item $id ×1',
                  'body': 'Ordered by Kent',
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                  'read': false,
                  'image_url': null,
                },
            ],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: NotificationInboxPage(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('notifications-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Delete (2)'), findsOneWidget);

    await tester.tap(find.text('Delete (2)'));
    await tester.pumpAndSettle();
    expect(deletedMany, containsAll([41, 40]));
    expect(find.text('No notifications yet'), findsOneWidget);
  });
}
