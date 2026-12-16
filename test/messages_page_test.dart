import 'package:campushub/module_app/controllers/chat_controller.dart';
import 'package:campushub/module_app/models/chat_conversation.dart';
import 'package:campushub/module_app/models/chat_message.dart';
import 'package:campushub/module_app/screens/messages_screen.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/widgets/home/home_preview_cards.dart';
import 'package:campushub/module_app/widgets/navigation/drawer_page_scaffold.dart';
import 'package:campushub/module_app/widgets/navigation/header_search_button.dart';
import 'package:campushub/module_app/widgets/navigation/scoped_search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final testUser = AuthUser.fromJson({
    'id': 1,
    'username': '2026001234',
    'full_name': 'Ana Student',
    'first_name': 'Ana',
    'last_name': 'Student',
    'user_type': 'student',
    'email': 'ana@example.test',
  });

  tearDown(() => ChatController.instance.disconnect());

  testWidgets(
    'MessagesPage renders curved navy header, search without icon, tabs, and rows with unread/read styles',
    (tester) async {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final earlier = DateTime(now.year, 1, 12, 9, 15);
      final sample = [
        ChatConversation(
          id: 1,
          title: '',
          unreadCount: 2,
          updatedAt: now,
          participants: const [
            ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
            ChatParticipant(actorKey: 'mobile:4', displayName: 'Seller 4'),
          ],
          lastMessage: ChatMessage(
            id: 11,
            conversationId: 1,
            senderKey: 'mobile:4',
            senderName: 'Seller 4',
            body: 'Your Pancit Canton is ready for pickup.',
            createdAt: now,
          ),
        ),
        ChatConversation(
          id: 2,
          title: '',
          unreadCount: 0,
          updatedAt: yesterday,
          participants: const [
            ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
            ChatParticipant(actorKey: 'mobile:2', displayName: 'Seller 2'),
          ],
          lastMessage: ChatMessage(
            id: 12,
            conversationId: 2,
            senderKey: 'mobile:1',
            senderName: 'Ana Student',
            body: 'Thank you po!',
            createdAt: yesterday,
          ),
        ),
        ChatConversation(
          id: 3,
          title: '',
          unreadCount: 0,
          updatedAt: earlier,
          participants: const [
            ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
            ChatParticipant(
              actorKey: 'admin:1',
              displayName: 'CampusHub Admin',
            ),
          ],
          lastMessage: ChatMessage(
            id: 13,
            conversationId: 3,
            senderKey: 'admin:1',
            senderName: 'CampusHub Admin',
            body: 'Your seller application was approved.',
            createdAt: earlier,
          ),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: MessagesPage(
            fromDrawer: true,
            user: testUser,
            drawer: const Drawer(child: Text('Drawer')),
            initializeChat: () async {
              ChatController.instance.seedForTest(
                actorKey: 'mobile:1',
                conversations: sample,
              );
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Navy header and no big heading / orange dot / search prefix icon
      final headerFinder = find.byKey(const ValueKey('drawer-navy-header'));
      expect(headerFinder, findsOneWidget);
      final headerDecoration =
          tester.widget<DecoratedBox>(headerFinder).decoration as BoxDecoration;
      expect(headerDecoration.color, HomeAppColors.navy);
      expect(
        headerDecoration.borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(18)),
      );
      expect(find.byType(DrawerPageScaffold), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        HomeAppColors.navy,
      );
      expect(find.byType(HeaderSearchButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('messages-search-bar')),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find
            .descendant(
              of: find.byType(DrawerPageScaffold),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            )
            .first,
      );
      expect(region.value.statusBarIconBrightness, Brightness.light);
      expect(find.text('Messages'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Messages')).style?.color,
        Colors.white,
      );
      expect(find.text('Search messages\u2026'), findsOneWidget);
      final searchPill = find.byKey(const ValueKey('messages-search-bar'));
      expect(searchPill, findsOneWidget);
      final searchHintText = tester.widget<Text>(
        find.descendant(
          of: searchPill,
          matching: find.text('Search messages\u2026'),
        ),
      );
      expect(searchHintText.style?.color, HomeAppColors.ink);

      // Tabs: All & Unread
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);

      // Rows, "You: " prefix, Yesterday & Month/Day formatting, unread dot without number badge
      expect(find.text('S4'), findsOneWidget);
      expect(find.text('Seller 4'), findsOneWidget);
      expect(find.text('You: Thank you po!'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Jan 12'), findsOneWidget);
      expect(find.text('2'), findsNothing);
      expect(
        find.byKey(const ValueKey('conversation-unread-dot-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('conversation-unread-dot-2')),
        findsNothing,
      );

      final unreadNameStyle = tester.widget<Text>(find.text('Seller 4')).style!;
      final readMsgStyle = tester
          .widget<Text>(find.text('You: Thank you po!'))
          .style!;
      expect(unreadNameStyle.fontWeight, FontWeight.w600);
      expect(unreadNameStyle.color, HomeAppColors.navy);
      expect(readMsgStyle.fontWeight, FontWeight.w400);
      expect(readMsgStyle.color, HomeAppColors.ink);

      // Filter by Unread tab
      await tester.tap(find.byKey(const ValueKey('messages-chip-unread')));
      await tester.pumpAndSettle();
      expect(find.text('Seller 4'), findsOneWidget);
      expect(find.text('Seller 2'), findsNothing);

      // Filter by search text via zoom search page
      await tester.tap(find.byKey(const ValueKey('messages-chip-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('messages-search-bar')));
      await tester.pumpAndSettle();
      expect(
        find.byType(ScopedSearchPage<ChatConversation>),
        findsOneWidget,
      );
      final messageSearchField = find.byKey(
        const ValueKey('messages-search-field'),
      );
      expect(
        tester.widget<TextField>(messageSearchField).focusNode!.hasFocus,
        isTrue,
      );
      await tester.enterText(messageSearchField, 'Pancit');
      await tester.pumpAndSettle();
      expect(find.text('Seller 4'), findsOneWidget);
      expect(find.text('Seller 2'), findsNothing);
    },
  );

  testWidgets(
    'MessagesPage handles 10s timeout -> Unable to Load Messages + Retry and empty states',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MessagesPage(
            fromDrawer: true,
            user: testUser,
            loadTimeout: const Duration(milliseconds: 20),
            initializeChat: () async {
              attempts++;
              if (attempts == 1) {
                await Future<void>.delayed(const Duration(milliseconds: 60));
                return false;
              }
              ChatController.instance.seedForTest(actorKey: 'mobile:1');
              return true;
            },
          ),
        ),
      );
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .color,
        HomeAppColors.navy,
      );
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Unable to Load Messages'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('No Messages Yet'), findsOneWidget);
      expect(
        find.text('Chat with sellers from a product page.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('messages-chip-unread')));
      await tester.pumpAndSettle();
      expect(find.text('No Unread Messages'), findsOneWidget);
      expect(find.text("You're all caught up."), findsOneWidget);
    },
  );

  testWidgets(
    'Standalone MessagesPage renders unified navy header without white AppBar',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MessagesPage(
            initializeChat: () async {
              ChatController.instance.seedForTest(
                actorKey: 'mobile:1',
                conversations: const [],
              );
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DrawerPageScaffold), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        HomeAppColors.navy,
      );
      expect(find.byType(HeaderSearchButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('messages-search-bar')),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      final headerFinder = find.byKey(const ValueKey('drawer-navy-header'));
      expect(headerFinder, findsOneWidget);
      final decoration =
          tester.widget<DecoratedBox>(headerFinder).decoration as BoxDecoration;
      expect(decoration.color, HomeAppColors.navy);
      expect(
        decoration.borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(18)),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('messages-search-bar'))).bottom,
        lessThanOrEqualTo(tester.getRect(headerFinder).bottom),
      );
    },
  );

  testWidgets(
    'MessagesPage collapses title bar on scroll down, snaps back on scroll up, and keeps search pinned',
    (tester) async {
      final sample = List<ChatConversation>.generate(
        14,
        (i) => ChatConversation(
          id: i + 1,
          title: '',
          unreadCount: i == 0 ? 1 : 0,
          updatedAt: DateTime.utc(2026, 11, 30, 8, i),
          participants: [
            const ChatParticipant(
              actorKey: 'mobile:1',
              displayName: 'Ana Student',
            ),
            ChatParticipant(
              actorKey: 'mobile:${i + 20}',
              displayName: 'Seller ${i + 1}',
            ),
          ],
          lastMessage: ChatMessage(
            id: i + 100,
            conversationId: i + 1,
            senderKey: 'mobile:${i + 20}',
            senderName: 'Seller ${i + 1}',
            body: 'Latest message number ${i + 1}',
            createdAt: DateTime.utc(2026, 11, 30, 8, i),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MessagesPage(
            fromDrawer: true,
            user: testUser,
            drawer: const Drawer(child: Text('Drawer')),
            initializeChat: () async {
              ChatController.instance.seedForTest(
                actorKey: 'mobile:1',
                conversations: sample,
              );
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sliverAppBar = tester.widget<SliverAppBar>(
        find.byType(SliverAppBar),
      );
      expect(sliverAppBar.floating, isTrue);
      expect(sliverAppBar.snap, isTrue);
      expect(sliverAppBar.pinned, isFalse);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);

      await tester.drag(
        find.byKey(const PageStorageKey('messages-scroll')),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      expect(find.text('Messages'), findsNothing);
      expect(
        find.byKey(const ValueKey('messages-search-bar')),
        findsOneWidget,
      );

      await tester.drag(
        find.byKey(const PageStorageKey('messages-scroll')),
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      expect(find.text('Messages'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ChatConversationScreen groups bubbles, toggles tap timestamps, renders markers/input, and shows Sent/Seen',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.now();
      final todayAt10 = DateTime(now.year, now.month, now.day, 10, 0);
      final todayAt10_01 = DateTime(now.year, now.month, now.day, 10, 1);
      final todayAt10_15 = DateTime(now.year, now.month, now.day, 10, 15);
      final yesterday = DateTime(now.year, now.month, now.day - 1, 9, 30);

      final peer = const ChatParticipant(
        actorKey: 'mobile:4',
        displayName: 'Seller 4',
        lastReadMessageId: 4,
      );
      const me = ChatParticipant(
        actorKey: 'mobile:1',
        displayName: 'Ana Student',
      );
      final convo = ChatConversation(
        id: 7,
        title: '',
        updatedAt: todayAt10_15,
        participants: [me, peer],
      );
      ChatController.instance.seedForTest(
        actorKey: 'mobile:1',
        conversations: [convo],
      );

      final seededMessages = [
        ChatMessage(
          id: 1,
          conversationId: 7,
          senderKey: 'mobile:4',
          senderName: 'Seller 4',
          body: 'Yesterday note',
          createdAt: yesterday,
        ),
        ChatMessage(
          id: 2,
          conversationId: 7,
          senderKey: 'mobile:4',
          senderName: 'Seller 4',
          body: 'First incoming',
          createdAt: todayAt10,
        ),
        ChatMessage(
          id: 3,
          conversationId: 7,
          senderKey: 'mobile:4',
          senderName: 'Seller 4',
          body: '[re:Earlier question]\nSecond incoming in 2m group',
          createdAt: todayAt10_01,
        ),
        ChatMessage(
          id: 4,
          conversationId: 7,
          senderKey: 'mobile:1',
          senderName: 'Ana Student',
          body: '[fwd]\nForwarded update',
          createdAt: todayAt10_15,
        ),
        ChatMessage(
          id: 5,
          conversationId: 7,
          senderKey: 'mobile:1',
          senderName: 'Ana Student',
          body: 'Unread tail outgoing',
          createdAt: todayAt10_15.add(const Duration(minutes: 5)),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ChatConversationScreen(
            conversation: convo,
            loadMessages: (_) async => seededMessages,
            refreshConversations: () async {},
            markRead: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Date separators
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      // Markers rendered cleanly without raw prefix strings
      expect(find.textContaining('[re:'), findsNothing);
      expect(find.textContaining('[fwd]'), findsNothing);
      expect(find.text('Seller 4 replied to you'), findsOneWidget);
      expect(find.text('Earlier question'), findsOneWidget);
      expect(find.text('Second incoming in 2m group'), findsOneWidget);
      expect(find.text('Forwarded'), findsOneWidget);
      expect(find.text('Forwarded update'), findsOneWidget);

      // Only last bubble in incoming group shows avatar (yesterday + today group = 2)
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('S4'),
        ),
        findsNWidgets(2),
      );

      // Tap non-last bubble in group (id 2, 10:00 AM) to toggle timestamp
      expect(find.text('10:00 AM'), findsNothing);
      await tester.tap(find.text('First incoming'));
      await tester.pumpAndSettle();
      expect(find.text('10:00 AM'), findsOneWidget);
      await tester.tap(find.text('First incoming'));
      await tester.pumpAndSettle();
      expect(find.text('10:00 AM'), findsNothing);

      // Delivery status appears only once under my last message ('Sent' because id 5 > lastRead 4)
      expect(find.text('Sent'), findsOneWidget);
      expect(find.text('Delivered'), findsNothing);

      // Input bar styling & attach menu
      final input = tester.widget<TextField>(
        find.byKey(const ValueKey('chat-message-input')),
      );
      expect(input.style?.color, HomeAppColors.navy);
      expect(input.decoration?.hintText, 'Message\u2026');
      expect(input.decoration?.hintStyle?.color, HomeAppColors.ink);
      expect(input.decoration?.fillColor, Colors.white);

      await tester.tap(find.byTooltip('Add attachment'));
      await tester.pumpAndSettle();
      expect(find.text('Add to message'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ChatConversationScreen supports long-press sheet (Reply/Copy/Forward/Delete for Me), swipe-to-reply, and local Clear Chat',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final now = DateTime.now();
      final convo1 = ChatConversation(
        id: 10,
        title: '',
        updatedAt: now,
        participants: const [
          ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
          ChatParticipant(
            actorKey: 'mobile:4',
            displayName: 'Seller 4',
            lastReadMessageId: 100,
          ),
        ],
      );
      final convo2 = ChatConversation(
        id: 11,
        title: '',
        updatedAt: now.subtract(const Duration(minutes: 5)),
        participants: const [
          ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
          ChatParticipant(actorKey: 'mobile:9', displayName: 'Campus Bakery'),
        ],
      );
      ChatController.instance.seedForTest(
        actorKey: 'mobile:1',
        conversations: [convo1, convo2],
      );

      final sentCalls = <(int, String)>[];
      final longText =
          'This is a long product inquiry text that clearly exceeds eighty characters for testing quote truncation neatly';
      final initialMessages = [
        ChatMessage(
          id: 99,
          conversationId: 10,
          senderKey: 'mobile:4',
          senderName: 'Seller 4',
          body: longText,
          createdAt: now.subtract(const Duration(minutes: 3)),
        ),
        ChatMessage(
          id: 100,
          conversationId: 10,
          senderKey: 'mobile:1',
          senderName: 'Ana Student',
          body: 'My seen message',
          createdAt: now,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ChatConversationScreen(
            conversation: convo1,
            loadMessages: (_) async => initialMessages,
            refreshConversations: () async {},
            markRead: (_, _) async {},
            sendMessage: (id, body) async {
              sentCalls.add((id, body));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Seen shown for lastReadMessageId >= id 100
      expect(find.text('Seen'), findsOneWidget);

      // Long-press action sheet -> 4 icon actions + Copy
      await tester.longPress(find.text('My seen message'));
      await tester.pumpAndSettle();
      for (final label in ['Reply', 'Copy', 'Forward', 'Delete for Me']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byIcon(LucideIcons.reply), findsOneWidget);
      expect(find.byIcon(LucideIcons.copy), findsOneWidget);
      expect(find.byIcon(LucideIcons.forward), findsOneWidget);
      expect(find.byIcon(LucideIcons.trash2), findsOneWidget);

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(copiedText, 'My seen message');
      expect(find.text('Copied'), findsOneWidget);

      // Forward action -> full-screen Send To page
      await tester.longPress(find.text('My seen message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forward'));
      await tester.pumpAndSettle();
      expect(find.text('Send To'), findsOneWidget);
      expect(find.text('Seller 4'), findsNothing);
      expect(find.text('Campus Bakery'), findsOneWidget);
      final initialSendBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('send-to-submit-button')),
      );
      expect(initialSendBtn.onPressed, isNull);
      await tester.tap(find.text('Campus Bakery'));
      await tester.pumpAndSettle();
      final enabledSendBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('send-to-submit-button')),
      );
      expect(enabledSendBtn.onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('send-to-submit-button')));
      await tester.pumpAndSettle();
      expect(sentCalls.last.$1, 11);
      expect(sentCalls.last.$2, '[fwd]\nMy seen message');
      expect(find.text('Sent'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Delete for Me hides locally only
      await tester.longPress(find.text('My seen message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete for Me'));
      await tester.pumpAndSettle();
      expect(find.text('My seen message'), findsNothing);

      // Swipe right to Reply + send with max 80 char quote marker
      await tester.drag(find.text(longText), const Offset(140, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chat-reply-bar')), findsOneWidget);
      expect(find.text('Replying to Seller 4'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('chat-message-input')),
        'Sounds good',
      );
      await tester.tap(find.byKey(const ValueKey('chat-send-button')));
      await tester.pumpAndSettle();
      final sentReply = sentCalls.last.$2;
      expect(sentReply.startsWith('[re:'), isTrue);
      final bracketEnd = sentReply.indexOf(']');
      expect(bracketEnd - 4, lessThanOrEqualTo(80));
      expect(sentReply.endsWith('Sounds good'), isTrue);
      expect(find.byKey(const ValueKey('chat-reply-bar')), findsNothing);

      // App bar Clear Chat dialog -> removes messages locally
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Clear This Chat?'), findsOneWidget);
      expect(
        find.text('Messages will be removed from this device.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text(longText), findsNothing);
      expect(find.text('Send the first message'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ChatConversationScreen Send To page deduplicates chats, excludes current chat, filters by name, and multi-sends',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.now();
      final current = ChatConversation(
        id: 10,
        title: '',
        updatedAt: now,
        participants: const [
          ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
          ChatParticipant(actorKey: 'mobile:4', displayName: 'Current Seller'),
        ],
      );
      final bakery = ChatConversation(
        id: 11,
        title: '',
        updatedAt: now.subtract(const Duration(minutes: 2)),
        participants: const [
          ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
          ChatParticipant(actorKey: 'mobile:9', displayName: 'Campus Bakery'),
        ],
      );
      final hostel = ChatConversation(
        id: 12,
        title: '',
        updatedAt: now.subtract(const Duration(minutes: 4)),
        participants: const [
          ChatParticipant(actorKey: 'mobile:1', displayName: 'Ana Student'),
          ChatParticipant(actorKey: 'mobile:12', displayName: 'USTP Hostel'),
        ],
      );
      ChatController.instance.seedForTest(
        actorKey: 'mobile:1',
        conversations: [current, bakery, bakery, hostel],
      );

      final sentCalls = <(int, String)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: ChatConversationScreen(
            conversation: current,
            loadMessages: (_) async => [
              ChatMessage(
                id: 50,
                conversationId: 10,
                senderKey: 'mobile:4',
                senderName: 'Current Seller',
                body: 'Hello buyers',
                createdAt: now,
              ),
            ],
            refreshConversations: () async {},
            markRead: (_, _) async {},
            sendMessage: (id, body) async {
              sentCalls.add((id, body));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Hello buyers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forward'));
      await tester.pumpAndSettle();

      expect(find.text('Send To'), findsOneWidget);
      expect(find.text('Current Seller'), findsNothing);
      expect(find.text('Campus Bakery'), findsOneWidget);
      expect(find.text('USTP Hostel'), findsOneWidget);

      // Search by conversation name
      await tester.enterText(
        find.byKey(const ValueKey('send-to-search-field')),
        'Bakery',
      );
      await tester.pumpAndSettle();
      expect(find.text('Campus Bakery'), findsOneWidget);
      expect(find.text('USTP Hostel'), findsNothing);

      await tester.tap(find.text('Campus Bakery'));
      await tester.pumpAndSettle();
      expect(find.text('Send'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('send-to-search-field')),
        '',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('USTP Hostel'));
      await tester.pumpAndSettle();
      expect(find.text('Send (2)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('send-to-submit-button')));
      await tester.pumpAndSettle();

      expect(sentCalls, [
        (11, '[fwd]\nHello buyers'),
        (12, '[fwd]\nHello buyers'),
      ]);
      expect(find.text('Sent To'), findsNothing);
      expect(find.text('Sent to 2 chats'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
