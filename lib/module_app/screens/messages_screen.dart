import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' show GetBuilder;
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/chat_controller.dart';
import '../controllers/screen_controller.dart';
import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../services/auth_service.dart';
import '../theme/app_typography.dart';
import '../widgets/home/home_preview_cards.dart';
import '../widgets/navigation/drawer_page_scaffold.dart';
import '../widgets/navigation/drawer_route.dart';
import '../widgets/navigation/header_search_button.dart';
import '../widgets/navigation/scoped_search_page.dart';
import '../widgets/product_image.dart';

part '../controllers/screens/messages_screen_controllers.dart';

String chatInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return 'CH';
  if (parts.length == 1) {
    final value = parts.first;
    return value.substring(0, value.length >= 2 ? 2 : 1).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

class _ConversationAvatar extends StatelessWidget {
  const _ConversationAvatar({required this.name, this.avatarUrl = ''});

  final String name;
  final String avatarUrl;

  Widget _initialsCircle() => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFFEEF0F8),
      shape: BoxShape.circle,
    ),
    child: Text(
      chatInitials(name),
      style: const TextStyle(
        fontFamily: AppTypography.family,
        color: HomeAppColors.navy,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final resolved = avatarUrl.trim().isEmpty
        ? ''
        : ProductImage.resolveUrl(avatarUrl);
    if (resolved.isEmpty) return _initialsCircle();
    return ClipOval(
      child: SizedBox(
        width: 42,
        height: 42,
        child: Image.network(
          resolved,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initialsCircle(),
        ),
      ),
    );
  }
}

class _ChatProfileAvatar extends StatelessWidget {
  const _ChatProfileAvatar({
    required this.name,
    this.size = 52,
    this.fontSize = 16,
    this.borderWidth = 2,
  });

  final String name;
  final double size;
  final double fontSize;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MessagesPage.primaryNavy,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: borderWidth),
        boxShadow: const [BoxShadow(color: Color(0xFFDBE3EF), spreadRadius: 1)],
      ),
      child: Text(
        chatInitials(name),
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value + index * 0.18) % 1.0;
            final bounce = phase < 0.4
                ? Curves.easeOut.transform(phase / 0.4)
                : phase < 0.8
                ? Curves.easeIn.transform((0.8 - phase) / 0.4)
                : 0.0;
            return Padding(
              padding: EdgeInsets.only(right: index == 2 ? 0 : 6),
              child: Transform.translate(
                offset: Offset(0, -5 * bounce),
                child: Opacity(
                  opacity: 0.35 + (0.65 * bounce),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF64748B),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({
    super.key,
    this.fromDrawer = false,
    this.user,
    this.drawer,
    this.onNotifications,
    this.onProfile,
    this.initializeChat,
    this.loadTimeout = const Duration(seconds: 10),
  });

  static const Color primaryNavy = Color(0xFF1A1851);

  final bool fromDrawer;
  final AuthUser? user;
  final Widget? drawer;
  final VoidCallback? onNotifications;
  final VoidCallback? onProfile;
  final Future<bool> Function()? initializeChat;
  final Duration loadTimeout;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  static const _tabs = <(String label, String value)>[
    ('All', 'all'),
    ('Unread', 'unread'),
  ];

  late final MessagesPageController _screen = MessagesPageController(
    () => widget,
  );

  @override
  Widget build(BuildContext context) => GetBuilder<MessagesPageController>(
    init: _screen,
    global: false,
    autoRemove: false,
    builder: (_) => _buildView(context),
  );

  @override
  void initState() {
    super.initState();
    ChatController.instance.addListener(_chatChanged);
    _initialize();
  }

  @override
  void dispose() {
    _screen.onDelete();
    ChatController.instance.removeListener(_chatChanged);
    super.dispose();
  }

  void _chatChanged() {
    if (mounted) _screen.change(() {});
  }

  Future<void> _initialize() async {
    _screen.change(() {
      _screen._loading = true;
      _screen._error = null;
    });
    try {
      final runner =
          widget.initializeChat ?? () => ChatController.instance.initialize();
      final authenticated = await runner().timeout(widget.loadTimeout);
      if (!authenticated) {
        throw const ChatException(
          'Please log in again to connect to CampusHub Chat.',
        );
      }
    } on TimeoutException {
      _screen._error = 'Request timed out.';
    } catch (error) {
      _screen._error = error.toString();
    }
    if (mounted) _screen.change(() => _screen._loading = false);
  }

  List<ChatConversation> get _visibleConversations {
    return ChatController.instance.conversations
        .where((conversation) {
          if (_screen._tab == 'unread' && conversation.unreadCount <= 0) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  bool _matchesConversation(ChatConversation conversation, String query) {
    final actorKey = ChatController.instance.actorKey;
    final name = conversation.displayNameFor(actorKey).toLowerCase();
    final preview = conversation.lastMessage?.body.toLowerCase() ?? '';
    return name.contains(query) || preview.contains(query);
  }

  Future<void> _refresh() async {
    try {
      await ChatController.instance.refreshConversations().timeout(
        widget.loadTimeout,
      );
      if (mounted) _screen.change(() => _screen._error = null);
    } catch (error) {
      if (mounted) _screen.change(() => _screen._error = error.toString());
    }
  }

  void _openMessagesSearch() {
    Navigator.of(context).push(
      searchZoomRoute<void>(
        ScopedSearchPage<ChatConversation>(
          searchFieldKey: const ValueKey('messages-search-field'),
          hintText: 'Search messages\u2026',
          listenable: ChatController.instance,
          loadItems: () => ChatController.instance.conversations,
          matches: _matchesConversation,
          listPadding: const EdgeInsets.only(top: 4, bottom: 16),
          separatorBuilder: (_, _) => const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFE2E8F0),
          ),
          itemBuilder: (searchContext, conversation) => _ConversationTile(
            conversation: conversation,
            actorKey: ChatController.instance.actorKey,
            onTap: () => Navigator.of(searchContext).push(
              MaterialPageRoute(
                builder: (_) =>
                    ChatConversationScreen(conversation: conversation),
              ),
            ),
          ),
          emptyStateBuilder: (_) => _messagesStateBlock(
            title: 'No Messages Yet',
            subtitle: 'Chat with sellers from a product page.',
          ),
          noMatchesBuilder: (_, _) => _messagesStateBlock(
            title: 'No Matching Messages',
            subtitle: 'Try another search keyword.',
          ),
        ),
      ),
    );
  }

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
    child: HeaderSearchButton(
      key: const ValueKey('messages-search-bar'),
      asSearchBar: true,
      hint: 'Search messages\u2026',
      hintColor: HomeAppColors.ink,
      showLeadingIcon: false,
      onPressed: _openMessagesSearch,
    ),
  );

  Widget _tabChips() => SingleChildScrollView(
    key: const ValueKey('messages-filter-chips'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    child: Row(
      children: [
        for (final (label, value) in _tabs)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: _screen._tab == value
                  ? HomeAppColors.navy
                  : HomeAppColors.white,
              shape: StadiumBorder(
                side: BorderSide(
                  color: _screen._tab == value
                      ? HomeAppColors.navy
                      : HomeAppColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('messages-chip-$value'),
                onTap: () => _screen.setTab(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 13,
                      fontWeight: _screen._tab == value
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: _screen._tab == value
                          ? HomeAppColors.white
                          : HomeAppColors.navy,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _messagesStateBlock({
    required String title,
    required String subtitle,
    Widget? action,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFEEF0F8),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.message_text_copy,
              size: 20,
              color: HomeAppColors.navy,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTypography.family,
              color: HomeAppColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTypography.family,
              color: HomeAppColors.ink,
              fontSize: 12,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 16), action],
        ],
      ),
    ),
  );

  Widget _emptyOrErrorBlock() {
    if (_screen._error != null) {
      return _messagesStateBlock(
        title: 'Unable to Load Messages',
        subtitle: _screen._error!,
        action: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: HomeAppColors.navy,
            foregroundColor: HomeAppColors.white,
            minimumSize: const Size(120, 42),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _initialize,
          child: const Text('Retry'),
        ),
      );
    }
    if (_screen._tab == 'unread') {
      return _messagesStateBlock(
        title: 'No Unread Messages',
        subtitle: 'You\'re all caught up.',
      );
    }
    return _messagesStateBlock(
      title: 'No Messages Yet',
      subtitle: 'Chat with sellers from a product page.',
    );
  }

  List<Widget> _messagesSlivers() {
    final conversations = _visibleConversations;
    return [
      SliverToBoxAdapter(child: _tabChips()),
      if (_screen._loading)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(color: HomeAppColors.navy),
          ),
        )
      else if (_screen._error != null || conversations.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _emptyOrErrorBlock(),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          sliver: SliverList.separated(
            itemCount: conversations.length,
            separatorBuilder: (_, _) => const Divider(
              height: 1,
              thickness: 1,
              color: Color(0xFFE2E8F0),
            ),
            itemBuilder: (context, index) {
              final conversation = conversations[index];
              return _ConversationTile(
                conversation: conversation,
                actorKey: ChatController.instance.actorKey,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ChatConversationScreen(conversation: conversation),
                  ),
                ),
              );
            },
          ),
        ),
    ];
  }

  Widget _buildView(BuildContext context) {
    final fromDrawer = widget.fromDrawer || widget.drawer != null;
    return DrawerPageScaffold(
      title: 'Messages',
      user: widget.user,
      navyHeader: true,
      headerBottom: _searchBar(),
      drawer: fromDrawer ? widget.drawer : null,
      onNotifications: widget.onNotifications,
      onProfile: widget.onProfile,
      scrollKey: const PageStorageKey('messages-scroll'),
      onRefresh: _screen._loading ? null : _refresh,
      bodySlivers: _messagesSlivers(),
      body: const SizedBox.shrink(),
    );
  }
}

class _SelectionCircle extends StatelessWidget {
  const _SelectionCircle({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? HomeAppColors.navy : Colors.transparent,
        shape: BoxShape.circle,
        border: selected
            ? null
            : Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
      ),
      child: selected
          ? const Icon(
              Icons.check_rounded,
              size: 14,
              color: HomeAppColors.white,
            )
          : null,
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.actorKey,
    required this.onTap,
    this.selected,
  });

  final ChatConversation conversation;
  final String actorKey;
  final VoidCallback onTap;
  final bool? selected;

  String get _name => conversation.displayNameFor(actorKey);

  String get _avatarUrl => conversation.otherParticipant(actorKey)?.avatarUrl ?? '';

  String get _previewText {
    final last = conversation.lastMessage;
    if (last == null) return 'No messages yet';
    final parsed = _parseChatMessageBody(last.body);
    final preview = parsed.text.isNotEmpty
        ? parsed.text
        : (parsed.replyQuote ?? last.body);
    final sentByMe = actorKey.isNotEmpty && last.senderKey == actorKey;
    return sentByMe ? 'You: $preview' : preview;
  }

  String get _time {
    final date = conversation.lastMessage?.createdAt ?? conversation.updatedAt;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(date.year, date.month, date.day);
    final diffDays = today.difference(msgDay).inDays;
    if (diffDays == 0) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
    }
    if (diffDays == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthDay = '${months[date.month - 1]} ${date.day}';
    return date.year == now.year ? monthDay : '$monthDay, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final selectable = selected != null;
    final isUnread = !selectable && conversation.unreadCount > 0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _ConversationAvatar(name: _name, avatarUrl: _avatarUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      color: HomeAppColors.navy,
                      fontSize: 15,
                      fontWeight: selectable || isUnread
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.family,
                      color: isUnread ? HomeAppColors.navy : HomeAppColors.ink,
                      fontSize: selectable ? 12 : 13,
                      fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _time,
                  style: TextStyle(
                    fontFamily: AppTypography.family,
                    color: isUnread ? HomeAppColors.navy : HomeAppColors.ink,
                    fontSize: 11.5,
                    fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (isUnread) ...[
                  const SizedBox(height: 6),
                  Container(
                    key: ValueKey('conversation-unread-dot-${conversation.id}'),
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: HomeAppColors.navy,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
            if (selectable) ...[
              const SizedBox(width: 12),
              _SelectionCircle(
                key: ValueKey('send-to-check-${conversation.id}'),
                selected: selected!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParsedChatMessageBody {
  const _ParsedChatMessageBody({
    this.replyQuote,
    this.isForwarded = false,
    required this.text,
  });

  final String? replyQuote;
  final bool isForwarded;
  final String text;
}

final RegExp _replyMarkerPattern = RegExp(
  r'^\[re:([^\]]*)\]\s*(.*)$',
  dotAll: true,
);
final RegExp _forwardMarkerPattern = RegExp(r'^\[fwd\]\s*(.*)$', dotAll: true);

_ParsedChatMessageBody _parseChatMessageBody(String raw) {
  final replyMatch = _replyMarkerPattern.firstMatch(raw);
  if (replyMatch != null) {
    final quote = (replyMatch.group(1) ?? '').trim();
    final body = (replyMatch.group(2) ?? '').trimLeft();
    return _ParsedChatMessageBody(
      replyQuote: quote.isEmpty ? null : quote,
      text: body,
    );
  }
  final forwardMatch = _forwardMarkerPattern.firstMatch(raw);
  if (forwardMatch != null) {
    return _ParsedChatMessageBody(
      isForwarded: true,
      text: (forwardMatch.group(1) ?? '').trimLeft(),
    );
  }
  return _ParsedChatMessageBody(text: raw);
}

String _cleanQuoteText(String raw) {
  final stripped = _parseChatMessageBody(raw).text;
  final collapsed = stripped
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(']', ')')
      .trim();
  if (collapsed.length <= 80) return collapsed;
  return '${collapsed.substring(0, 77)}...';
}

String _cleanCopyText(String raw) => _parseChatMessageBody(raw).text.trim();

String _encodeReplyMessage(ChatMessage target, String body) {
  final quote = _cleanQuoteText(target.body);
  final trimmedBody = body.trim();
  if (quote.isEmpty) return trimmedBody;
  return '[re:$quote]\n$trimmedBody';
}

String _encodeForwardMessage(String raw) {
  final clean = _cleanCopyText(raw);
  if (clean.isEmpty) return '[fwd]';
  return '[fwd]\n$clean';
}

String _formatChatTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
}

String _formatChatDateSeparator(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diffDays = today.difference(target).inDays;
  if (diffDays == 0) return 'Today';
  if (diffDays == 1) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final monthDay = '${months[date.month - 1]} ${date.day}';
  return date.year == now.year ? monthDay : '$monthDay, ${date.year}';
}

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.conversation,
    this.loadMessages,
    this.refreshConversations,
    this.sendMessage,
    this.markRead,
  });

  final ChatConversation conversation;
  final Future<List<ChatMessage>> Function(int conversationId)? loadMessages;
  final Future<void> Function()? refreshConversations;
  final Future<void> Function(int conversationId, String text)? sendMessage;
  final Future<void> Function(int conversationId, int messageId)? markRead;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  late final ChatConversationScreenController _screen =
      ChatConversationScreenController(() => widget);

  @override
  Widget build(BuildContext context) =>
      GetBuilder<ChatConversationScreenController>(
        init: _screen,
        global: false,
        autoRemove: false,
        builder: (_) => _buildView(context),
      );

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  StreamSubscription<ChatMessage>? _subscription;
  StreamSubscription<int>? _clearSubscription;
  StreamSubscription<ChatTypingEvent>? _typingSubscription;
  StreamSubscription<ChatReadEvent>? _readSubscription;
  Timer? _typingStopTimer;

  String get _prefsHiddenKey =>
      'chat_hidden_${ChatController.instance.actorKey}_${widget.conversation.id}';
  String get _prefsClearedIdKey =>
      'chat_cleared_id_${ChatController.instance.actorKey}_${widget.conversation.id}';
  String get _prefsClearedAtKey =>
      'chat_cleared_at_${ChatController.instance.actorKey}_${widget.conversation.id}';

  @override
  void initState() {
    super.initState();
    _screen._peerLastReadId = widget.conversation.peerLastReadId(
      ChatController.instance.actorKey,
    );
    _messageController.addListener(_onComposerChanged);
    _subscription = ChatController.instance.messages.listen((message) {
      if (message.conversationId != widget.conversation.id || !mounted) return;
      _screen.change(() {
        _screen._remoteTyping = false;
        _screen._remoteTypingName = '';
        _upsertMessage(message);
      });
      if (message.senderKey != ChatController.instance.actorKey) {
        _markRead();
      }
      _scrollToBottom();
    });
    _clearSubscription = ChatController.instance.clearedConversations.listen((
      conversationId,
    ) {
      if (conversationId != widget.conversation.id || !mounted) return;
      _screen.change(() => _screen._messages.clear());
    });
    _typingSubscription = ChatController.instance.typingEvents.listen((event) {
      if (event.conversationId != widget.conversation.id || !mounted) return;
      _screen.change(() {
        _screen._remoteTyping = event.isTyping;
        _screen._remoteTypingName = event.isTyping ? event.name : '';
      });
      if (event.isTyping) _scrollToBottom();
    });
    _readSubscription = ChatController.instance.readEvents.listen((event) {
      if (event.conversationId != widget.conversation.id || !mounted) return;
      if (event.actorKey == ChatController.instance.actorKey) return;
      _screen.change(() {
        _screen._peerLastReadId = event.lastReadMessageId;
        _applyDeliveryStatuses();
      });
    });
    _load();
  }

  @override
  void dispose() {
    _screen.onDelete();
    _typingStopTimer?.cancel();
    if (_screen._typingActive) {
      ChatController.instance.sendTyping(
        widget.conversation.id,
        isTyping: false,
      );
    }
    _subscription?.cancel();
    _clearSubscription?.cancel();
    _typingSubscription?.cancel();
    _readSubscription?.cancel();
    _messageController.removeListener(_onComposerChanged);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _messageKey(ChatMessage message) {
    if (message.id > 0) return 'id:${message.id}';
    if (message.clientKey != null) return 'ck:${message.clientKey}';
    return 'tmp:${message.createdAt.microsecondsSinceEpoch}:${message.senderKey}:${message.body.hashCode}';
  }

  bool _isMessageHidden(ChatMessage message) {
    if (_screen._hiddenMessageKeys.contains(_messageKey(message))) return true;
    if (_screen._clearedUpToId > 0 &&
        message.id > 0 &&
        message.id <= _screen._clearedUpToId) {
      return true;
    }
    final clearedAt = _screen._clearedAt;
    if (clearedAt != null && !message.createdAt.isAfter(clearedAt)) {
      return true;
    }
    return false;
  }

  List<ChatMessage> _visibleMessages() => [
    for (final item in _screen._messages)
      if (!_isMessageHidden(item)) item,
  ];

  Future<void> _restoreLocalHiddenState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedHidden = prefs.getStringList(_prefsHiddenKey) ?? const [];
      _screen._hiddenMessageKeys.addAll(savedHidden);
      _screen._clearedUpToId = prefs.getInt(_prefsClearedIdKey) ?? 0;
      final clearedAtMs = prefs.getInt(_prefsClearedAtKey);
      _screen._clearedAt = clearedAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(clearedAtMs);
    } catch (_) {
      // Keep session in-memory visibility state if preferences are unavailable.
    }
  }

  Future<void> _persistLocalHiddenState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _prefsHiddenKey,
        _screen._hiddenMessageKeys.toList(growable: false),
      );
      await prefs.setInt(_prefsClearedIdKey, _screen._clearedUpToId);
      if (_screen._clearedAt != null) {
        await prefs.setInt(
          _prefsClearedAtKey,
          _screen._clearedAt!.millisecondsSinceEpoch,
        );
      }
    } catch (_) {
      // Best-effort persistence on this device.
    }
  }

  void _upsertMessage(ChatMessage message) {
    // Replace optimistic sending bubble when server confirms.
    final pendingIndex = _screen._messages.indexWhere(
      (item) =>
          item.isLocalPending &&
          item.body == message.body &&
          item.senderKey == message.senderKey,
    );
    if (pendingIndex >= 0 && !message.isLocalPending) {
      final oldKey = _messageKey(_screen._messages[pendingIndex]);
      if (_screen._hiddenMessageKeys.remove(oldKey)) {
        _screen._hiddenMessageKeys.add(_messageKey(message));
      }
      _screen._messages[pendingIndex] = message.copyWith(
        deliveryStatus: _statusFor(message),
        clientKey: _screen._messages[pendingIndex].clientKey,
      );
      _applyDeliveryStatuses();
      return;
    }
    if (_screen._messages.any(
      (item) => item.id == message.id && message.id > 0,
    )) {
      return;
    }
    if (message.clientKey != null &&
        _screen._messages.any((item) => item.clientKey == message.clientKey)) {
      final index = _screen._messages.indexWhere(
        (item) => item.clientKey == message.clientKey,
      );
      _screen._messages[index] = message.copyWith(
        deliveryStatus: _statusFor(message),
      );
      _applyDeliveryStatuses();
      return;
    }
    _screen._messages.add(
      message.copyWith(deliveryStatus: _statusFor(message)),
    );
    _applyDeliveryStatuses();
  }

  ChatDeliveryStatus _statusFor(ChatMessage message) {
    if (message.deliveryStatus == ChatDeliveryStatus.sending ||
        message.isLocalPending) {
      return ChatDeliveryStatus.sending;
    }
    if (message.id > 0 && _screen._peerLastReadId >= message.id) {
      return ChatDeliveryStatus.seen;
    }
    return ChatDeliveryStatus.delivered;
  }

  void _applyDeliveryStatuses() {
    for (var i = 0; i < _screen._messages.length; i++) {
      final message = _screen._messages[i];
      if (message.senderKey != ChatController.instance.actorKey) continue;
      if (message.deliveryStatus == ChatDeliveryStatus.sending) continue;
      _screen._messages[i] = message.copyWith(
        deliveryStatus: _statusFor(message),
      );
    }
  }

  void _onComposerChanged() {
    final hasText = _messageController.text.trim().isNotEmpty;
    if (hasText) {
      if (!_screen._typingActive) {
        _screen._typingActive = true;
        ChatController.instance.sendTyping(
          widget.conversation.id,
          isTyping: true,
        );
      }
      _typingStopTimer?.cancel();
      _typingStopTimer = Timer(const Duration(milliseconds: 1600), () {
        if (!_screen._typingActive) return;
        _screen._typingActive = false;
        ChatController.instance.sendTyping(
          widget.conversation.id,
          isTyping: false,
        );
      });
    } else if (_screen._typingActive) {
      _typingStopTimer?.cancel();
      _screen._typingActive = false;
      ChatController.instance.sendTyping(
        widget.conversation.id,
        isTyping: false,
      );
    }
  }

  Future<void> _load() async {
    try {
      await _restoreLocalHiddenState();
      final loadFn = widget.loadMessages ?? ChatController.instance.loadMessages;
      final refreshFn =
          widget.refreshConversations ??
          ChatController.instance.refreshConversations;
      final rows = await loadFn(widget.conversation.id);
      await refreshFn();
      ChatConversation? latest;
      for (final item in ChatController.instance.conversations) {
        if (item.id == widget.conversation.id) {
          latest = item;
          break;
        }
      }
      _screen._peerLastReadId =
          latest?.peerLastReadId(ChatController.instance.actorKey) ??
          widget.conversation.peerLastReadId(ChatController.instance.actorKey);
      _screen._messages
        ..clear()
        ..addAll(
          rows.map(
            (message) => message.copyWith(deliveryStatus: _statusFor(message)),
          ),
        );
      _applyDeliveryStatuses();
      _markRead();
    } catch (error) {
      _screen._error = error.toString();
    }
    if (mounted) {
      _screen.change(() => _screen._loading = false);
      _scrollToBottom();
    }
  }

  void _markRead() {
    if (_screen._messages.isEmpty) return;
    final markFn = widget.markRead ?? ChatController.instance.markRead;
    unawaited(markFn(widget.conversation.id, _screen._messages.last.id));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final rawText = _messageController.text.trim();
    if (rawText.isEmpty || _screen._sending) return;
    final replyingTo = _screen._replyingTo;
    final payload = replyingTo == null
        ? rawText
        : _encodeReplyMessage(replyingTo, rawText);
    _typingStopTimer?.cancel();
    if (_screen._typingActive) {
      _screen._typingActive = false;
      ChatController.instance.sendTyping(
        widget.conversation.id,
        isTyping: false,
      );
    }
    _screen.change(() {
      _screen._sending = true;
      _screen._replyingTo = null;
    });
    _messageController.clear();
    try {
      final sendFn = widget.sendMessage ?? ChatController.instance.sendMessage;
      await sendFn(widget.conversation.id, payload);
    } catch (error) {
      _messageController.text = rawText;
      if (mounted) {
        _screen.change(() => _screen._replyingTo = replyingTo);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
    if (mounted) _screen.change(() => _screen._sending = false);
  }

  void _startReply(ChatMessage message) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    _screen.change(() => _screen._replyingTo = message);
  }

  void _cancelReply() {
    _screen.change(() => _screen._replyingTo = null);
  }

  void _toggleExpandedTime(ChatMessage message) {
    final key = _messageKey(message);
    _screen.change(() {
      if (!_screen._expandedTimeKeys.add(key)) {
        _screen._expandedTimeKeys.remove(key);
      }
    });
  }

  Future<void> _copyMessage(ChatMessage message) async {
    final clean = _cleanCopyText(message.body);
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Copied')));
  }

  void _deleteMessageForMe(ChatMessage message) {
    final key = _messageKey(message);
    _screen.change(() {
      _screen._hiddenMessageKeys.add(key);
      if (_screen._replyingTo != null &&
          _messageKey(_screen._replyingTo!) == key) {
        _screen._replyingTo = null;
      }
    });
    unawaited(_persistLocalHiddenState());
  }

  Future<void> _openForwardScreen(ChatMessage message) async {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    final sendFn = widget.sendMessage ?? ChatController.instance.sendMessage;
    final sentCount = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => _ForwardSendToScreen(
          currentConversationId: widget.conversation.id,
          payload: _encodeForwardMessage(message.body),
          sendMessage: sendFn,
        ),
      ),
    );
    if (!mounted || sentCount == null || sentCount <= 0) return;
    final label = sentCount == 1 ? 'Sent' : 'Sent to $sentCount chats';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(label)));
  }

  void _showMessageActionsSheet(ChatMessage message) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
          child: Row(
            children: [
              _BubbleSheetAction(
                icon: LucideIcons.reply,
                label: 'Reply',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _startReply(message);
                },
              ),
              _BubbleSheetAction(
                icon: LucideIcons.copy,
                label: 'Copy',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_copyMessage(message));
                },
              ),
              _BubbleSheetAction(
                icon: LucideIcons.forward,
                label: 'Forward',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_openForwardScreen(message));
                },
              ),
              _BubbleSheetAction(
                icon: LucideIcons.trash2,
                label: 'Delete for Me',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _deleteMessageForMe(message);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Add to message',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_outlined,
                color: HomeAppColors.navy,
              ),
              title: const Text(
                'Photo',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.ink,
                ),
              ),
              onTap: () => _showAttachmentNotice(sheetContext),
            ),
            ListTile(
              leading: const Icon(
                Icons.insert_drive_file_outlined,
                color: HomeAppColors.navy,
              ),
              title: const Text(
                'Document',
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.ink,
                ),
              ),
              onTap: () => _showAttachmentNotice(sheetContext),
            ),
          ],
        ),
      ),
    );
  }

  void _showAttachmentNotice(BuildContext sheetContext) {
    Navigator.of(sheetContext).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Attachment upload is coming soon.')),
    );
  }

  Future<void> _clearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Clear This Chat?',
          style: TextStyle(
            fontFamily: AppTypography.family,
            color: HomeAppColors.navy,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: const Text(
          'Messages will be removed from this device.',
          style: TextStyle(
            fontFamily: AppTypography.family,
            color: HomeAppColors.ink,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: HomeAppColors.ink),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: HomeAppColors.navy),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final maxId = _screen._messages.fold<int>(
      _screen._clearedUpToId,
      (prev, item) => item.id > prev ? item.id : prev,
    );
    final latestAt = _screen._messages.fold<DateTime>(
      DateTime.now(),
      (prev, item) => item.createdAt.isAfter(prev) ? item.createdAt : prev,
    );
    _screen.change(() {
      _screen._clearedUpToId = maxId;
      _screen._clearedAt = latestAt;
      for (final item in _screen._messages) {
        _screen._hiddenMessageKeys.add(_messageKey(item));
      }
      _screen._replyingTo = null;
      _screen._expandedTimeKeys.clear();
    });
    unawaited(_persistLocalHiddenState());
  }

  Widget _buildView(BuildContext context) {
    final actorKey = ChatController.instance.actorKey;
    final peerName = widget.conversation.displayNameFor(actorKey);
    final peerAvatarUrl =
        widget.conversation.otherParticipant(actorKey)?.avatarUrl ?? '';
    final visibleMessages = _visibleMessages();
    final lastOutgoingVisibleIndex = visibleMessages.lastIndexWhere(
      (item) => item.senderKey == actorKey,
    );
    final replyingTo = _screen._replyingTo;
    final replyTargetName = replyingTo == null
        ? ''
        : (replyingTo.senderKey == actorKey
              ? 'yourself'
              : (replyingTo.senderName.isNotEmpty
                    ? replyingTo.senderName
                    : peerName));

    final timelineItems = <Widget>[];
    DateTime? prevDay;
    for (var i = 0; i < visibleMessages.length; i++) {
      final message = visibleMessages[i];
      final msgDay = DateTime(
        message.createdAt.year,
        message.createdAt.month,
        message.createdAt.day,
      );
      if (prevDay == null || msgDay != prevDay) {
        timelineItems.add(
          Padding(
            padding: EdgeInsets.only(top: prevDay == null ? 4 : 12, bottom: 10),
            child: Center(
              child: Text(
                _formatChatDateSeparator(message.createdAt),
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        );
      }
      prevDay = msgDay;

      final prev = i > 0 ? visibleMessages[i - 1] : null;
      final next = i + 1 < visibleMessages.length
          ? visibleMessages[i + 1]
          : null;
      final prevSameDay =
          prev != null &&
          DateTime(prev.createdAt.year, prev.createdAt.month, prev.createdAt.day) ==
              msgDay;
      final nextSameDay =
          next != null &&
          DateTime(next.createdAt.year, next.createdAt.month, next.createdAt.day) ==
              msgDay;
      final groupedWithPrev =
          prevSameDay &&
          prev.senderKey == message.senderKey &&
          message.createdAt.difference(prev.createdAt).abs().inSeconds <= 120;
      final groupedWithNext =
          nextSameDay &&
          next.senderKey == message.senderKey &&
          next.createdAt.difference(message.createdAt).abs().inSeconds <= 120;
      final outgoing = message.senderKey == actorKey;
      final msgKey = _messageKey(message);
      final isFirstInGroup = !groupedWithPrev;
      final isLastInGroup = !groupedWithNext;
      final showTappedTime = _screen._expandedTimeKeys.contains(msgKey);

      timelineItems.add(
        _MessageBubble(
          key: ValueKey('chat-bubble-$msgKey'),
          message: message,
          swipeKey: ValueKey('chat-swipe-$msgKey'),
          outgoing: outgoing,
          peerName: peerName,
          peerAvatarUrl: peerAvatarUrl,
          isFirstInGroup: isFirstInGroup,
          isLastInGroup: isLastInGroup,
          showTimestamp: isLastInGroup || showTappedTime,
          showDeliveryStatus: outgoing && i == lastOutgoingVisibleIndex,
          onTap: () => _toggleExpandedTime(message),
          onLongPress: () => _showMessageActionsSheet(message),
          onReplySwipe: () => _startReply(message),
        ),
      );
    }

    if (_screen._remoteTyping) {
      timelineItems.add(
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _ChatMiniAvatar(
                  name: _screen._remoteTypingName.isNotEmpty
                      ? _screen._remoteTypingName
                      : peerName,
                  avatarUrl: peerAvatarUrl,
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF0F8),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const _TypingDots(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: HomeAppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            _ChatProfileAvatar(
              name: peerName,
              size: 36,
              fontSize: 12,
              borderWidth: 1.5,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _screen._remoteTyping
                        ? '${_screen._remoteTypingName} is typing…'
                        : ChatController.instance.isConnected
                        ? 'Online'
                        : 'Connecting…',
                    style: const TextStyle(
                      fontFamily: AppTypography.family,
                      color: Color(0xFFE2E8F0),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            color: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) {
              if (value == 'clear') _clearChat();
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(
                value: 'clear',
                child: Text(
                  'Clear Chat',
                  style: TextStyle(
                    fontFamily: AppTypography.family,
                    color: HomeAppColors.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_screen._error != null)
            MaterialBanner(
              backgroundColor: const Color(0xFFEEF0F8),
              content: Text(
                _screen._error!,
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.ink,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _load,
                  child: const Text(
                    'Retry',
                    style: TextStyle(color: HomeAppColors.navy),
                  ),
                ),
              ],
            ),
          Expanded(
            child: _screen._loading
                ? const Center(
                    child: CircularProgressIndicator(color: HomeAppColors.navy),
                  )
                : timelineItems.isEmpty
                ? const Center(
                    child: Text(
                      'Send the first message',
                      style: TextStyle(
                        fontFamily: AppTypography.family,
                        color: HomeAppColors.ink,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    itemCount: timelineItems.length,
                    itemBuilder: (_, index) => timelineItems[index],
                  ),
          ),
          if (replyingTo != null)
            Container(
              key: const ValueKey('chat-reply-bar'),
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE8EAF0))),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.reply,
                    size: 16,
                    color: HomeAppColors.navy,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Replying to $replyTargetName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTypography.family,
                            color: HomeAppColors.navy,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _cleanQuoteText(replyingTo.body),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTypography.family,
                            color: HomeAppColors.ink,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cancel reply',
                    onPressed: _cancelReply,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: HomeAppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE8EAF0))),
              ),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: _showAddMenu,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFEEF0F8),
                      foregroundColor: HomeAppColors.navy,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    tooltip: 'Add attachment',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-message-input'),
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1900,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        color: HomeAppColors.navy,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Message\u2026',
                        hintStyle: const TextStyle(
                          fontFamily: AppTypography.family,
                          color: HomeAppColors.ink,
                          fontSize: 14,
                        ),
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: const BorderSide(
                            color: Color(0xFFE8EAF0),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: const BorderSide(
                            color: HomeAppColors.navy,
                            width: 1.2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const ValueKey('chat-send-button'),
                    onPressed: _screen._sending ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: HomeAppColors.navy,
                      foregroundColor: Colors.white,
                    ),
                    icon: _screen._sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubbleSheetAction extends StatelessWidget {
  const _BubbleSheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: HomeAppColors.navy),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                color: HomeAppColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChatMiniAvatar extends StatelessWidget {
  const _ChatMiniAvatar({required this.name, this.avatarUrl = ''});

  final String name;
  final String avatarUrl;

  static const double size = 28;

  Widget _initials() => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFFEEF0F8),
      shape: BoxShape.circle,
    ),
    child: Text(
      chatInitials(name),
      style: const TextStyle(
        fontFamily: AppTypography.family,
        color: HomeAppColors.navy,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final resolved = avatarUrl.trim().isEmpty
        ? ''
        : ProductImage.resolveUrl(avatarUrl);
    if (resolved.isEmpty) return _initials();
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          resolved,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _initials(),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.swipeKey,
    required this.outgoing,
    required this.peerName,
    required this.peerAvatarUrl,
    required this.isFirstInGroup,
    required this.isLastInGroup,
    required this.showTimestamp,
    this.showDeliveryStatus = false,
    required this.onTap,
    required this.onLongPress,
    required this.onReplySwipe,
  });

  final ChatMessage message;
  final Key swipeKey;
  final bool outgoing;
  final String peerName;
  final String peerAvatarUrl;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final bool showTimestamp;
  final bool showDeliveryStatus;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onReplySwipe;

  String get _deliveryLabel {
    switch (message.deliveryStatus) {
      case ChatDeliveryStatus.sending:
        return 'Sending';
      case ChatDeliveryStatus.seen:
        return 'Seen';
      case ChatDeliveryStatus.delivered:
        return 'Sent';
    }
  }

  BorderRadius get _bubbleRadius {
    const rOuter = Radius.circular(18);
    const rInner = Radius.circular(6);
    if (isFirstInGroup && isLastInGroup) return BorderRadius.circular(18);
    if (outgoing) {
      return BorderRadius.only(
        topLeft: rOuter,
        bottomLeft: rOuter,
        topRight: isFirstInGroup ? rOuter : rInner,
        bottomRight: isLastInGroup ? rOuter : rInner,
      );
    }
    return BorderRadius.only(
      topRight: rOuter,
      bottomRight: rOuter,
      topLeft: isFirstInGroup ? rOuter : rInner,
      bottomLeft: isLastInGroup ? rOuter : rInner,
    );
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parseChatMessageBody(message.body);
    final senderDisplay = message.senderName.isNotEmpty
        ? message.senderName
        : peerName;
    final avatarName = senderDisplay.isNotEmpty
        ? senderDisplay
        : (outgoing ? 'You' : 'CH');
    const avatarSpacerWidth = _ChatMiniAvatar.size + 8;

    Widget? markerHeader;
    if (parsed.replyQuote != null) {
      markerHeader = Padding(
        padding: EdgeInsets.only(
          bottom: 4,
          left: outgoing ? 0 : avatarSpacerWidth,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.reply, size: 12, color: HomeAppColors.ink),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                outgoing
                    ? 'You replied to $peerName'
                    : '$senderDisplay replied to you',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppTypography.family,
                  color: HomeAppColors.ink,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (parsed.isForwarded) {
      markerHeader = Padding(
        padding: EdgeInsets.only(
          bottom: 4,
          left: outgoing ? 0 : avatarSpacerWidth,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.forward, size: 12, color: HomeAppColors.ink),
            SizedBox(width: 4),
            Text(
              'Forwarded',
              style: TextStyle(
                fontFamily: AppTypography.family,
                color: HomeAppColors.ink,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    }

    final bubble = GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: outgoing ? HomeAppColors.navy : const Color(0xFFEEF0F8),
          borderRadius: _bubbleRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (parsed.replyQuote != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: outgoing
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.white.withValues(alpha: 0.78),
                  border: Border(
                    left: BorderSide(
                      color: outgoing
                          ? Colors.white.withValues(alpha: 0.85)
                          : HomeAppColors.navy,
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  parsed.replyQuote!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.family,
                    color: outgoing
                        ? Colors.white.withValues(alpha: 0.9)
                        : HomeAppColors.ink,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ),
              if (parsed.text.isNotEmpty) const SizedBox(height: 6),
            ],
            if (parsed.text.isNotEmpty || parsed.replyQuote == null)
              Text(
                parsed.text,
                style: TextStyle(
                  fontFamily: AppTypography.family,
                  color: outgoing ? Colors.white : HomeAppColors.navy,
                  fontSize: 14.5,
                  height: 1.35,
                ),
              ),
          ],
        ),
      ),
    );

    final rowContent = outgoing
        ? bubble
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isLastInGroup)
                _ChatMiniAvatar(name: avatarName, avatarUrl: peerAvatarUrl)
              else
                const SizedBox(width: _ChatMiniAvatar.size),
              const SizedBox(width: 8),
              bubble,
            ],
          );

    return _SwipeToReply(
      key: swipeKey,
      onTriggered: onReplySwipe,
      child: Padding(
        padding: EdgeInsets.only(bottom: isLastInGroup ? 12 : 4),
        child: Column(
          crossAxisAlignment: outgoing
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            ?markerHeader,
            Align(
              alignment: outgoing
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: rowContent,
            ),
            if (showTimestamp || showDeliveryStatus) ...[
              const SizedBox(height: 4),
              Padding(
                padding: EdgeInsets.only(left: outgoing ? 0 : avatarSpacerWidth),
                child: Column(
                  crossAxisAlignment: outgoing
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    if (showTimestamp)
                      Text(
                        _formatChatTime(message.createdAt),
                        style: const TextStyle(
                          fontFamily: AppTypography.family,
                          color: HomeAppColors.ink,
                          fontSize: 11,
                        ),
                      ),
                    if (showDeliveryStatus)
                      Text(
                        _deliveryLabel,
                        style: const TextStyle(
                          fontFamily: AppTypography.family,
                          color: HomeAppColors.ink,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwipeToReply extends StatefulWidget {
  const _SwipeToReply({
    super.key,
    required this.onTriggered,
    required this.child,
  });

  final VoidCallback onTriggered;
  final Widget child;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply> {
  static const double _triggerDistance = 44;
  static const double _maxOffset = 60;
  double _offset = 0;

  @override
  Widget build(BuildContext context) {
    final progress = (_offset / _triggerDistance).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (details) {
        if (details.delta.dx <= 0 && _offset == 0) return;
        setState(() {
          _offset = (_offset + details.delta.dx).clamp(0.0, _maxOffset);
        });
      },
      onHorizontalDragEnd: (_) {
        final triggered = _offset >= _triggerDistance;
        setState(() => _offset = 0);
        if (triggered) widget.onTriggered();
      },
      onHorizontalDragCancel: () {
        if (_offset != 0) setState(() => _offset = 0);
      },
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_offset > 2)
            Opacity(
              opacity: progress,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(
                  LucideIcons.reply,
                  size: 18,
                  color: HomeAppColors.navy,
                ),
              ),
            ),
          AnimatedContainer(
            duration: _offset == 0
                ? const Duration(milliseconds: 160)
                : Duration.zero,
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _ForwardSendToScreen extends StatefulWidget {
  const _ForwardSendToScreen({
    required this.currentConversationId,
    required this.payload,
    required this.sendMessage,
  });

  final int currentConversationId;
  final String payload;
  final Future<void> Function(int conversationId, String body) sendMessage;

  @override
  State<_ForwardSendToScreen> createState() => _ForwardSendToScreenState();
}

class _ForwardSendToScreenState extends State<_ForwardSendToScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _selectedIds = <int>{};
  bool _sending = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ChatConversation> get _uniqueConversations {
    final seenIds = <int>{};
    final items = <ChatConversation>[];
    for (final conversation in ChatController.instance.conversations) {
      if (conversation.id == widget.currentConversationId) continue;
      if (!seenIds.add(conversation.id)) continue;
      items.add(conversation);
    }
    return items;
  }

  List<ChatConversation> get _filteredConversations {
    final query = _searchController.text.trim().toLowerCase();
    final actorKey = ChatController.instance.actorKey;
    final all = _uniqueConversations;
    if (query.isEmpty) return all;
    return all
        .where(
          (conversation) => conversation
              .displayNameFor(actorKey)
              .toLowerCase()
              .contains(query),
        )
        .toList(growable: false);
  }

  void _toggleSelection(int id) {
    if (_sending) return;
    setState(() {
      if (!_selectedIds.add(id)) {
        _selectedIds.remove(id);
      }
    });
  }

  Future<void> _sendSelected() async {
    final targets = _uniqueConversations
        .where((conversation) => _selectedIds.contains(conversation.id))
        .toList(growable: false);
    if (targets.isEmpty || _sending) return;
    setState(() => _sending = true);
    var sentCount = 0;
    Object? firstError;
    for (final target in targets) {
      try {
        await widget.sendMessage(target.id, widget.payload);
        sentCount++;
      } catch (error) {
        firstError ??= error;
      }
    }
    if (!mounted) return;
    if (sentCount > 0) {
      Navigator.of(context).pop(sentCount);
      return;
    }
    setState(() => _sending = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(firstError?.toString() ?? 'Unable to send.')),
      );
  }

  Widget _searchField() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: TextField(
      key: const ValueKey('send-to-search-field'),
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      style: const TextStyle(
        fontFamily: AppTypography.family,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: HomeAppColors.ink,
      ),
      decoration: InputDecoration(
        hintText: 'Search conversations\u2026',
        hintStyle: const TextStyle(
          fontFamily: AppTypography.family,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: HomeAppColors.ink,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: HomeAppColors.ink,
        ),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: HomeAppColors.ink,
                ),
              ),
        filled: true,
        fillColor: HomeAppColors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: HomeAppColors.navy, width: 1.5),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final allOthers = _uniqueConversations;
    final filtered = _filteredConversations;
    final actorKey = ChatController.instance.actorKey;
    final selectedCount = _selectedIds.length;
    final buttonLabel = selectedCount >= 2 ? 'Send ($selectedCount)' : 'Send';
    final canSend = selectedCount > 0 && !_sending;

    return Scaffold(
      backgroundColor: HomeAppColors.white,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: HomeAppColors.white,
        surfaceTintColor: HomeAppColors.white,
        foregroundColor: HomeAppColors.navy,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        leading: const BackButton(),
        title: Text(
          'Send To',
          style: AppTypography.screenHeader.copyWith(color: HomeAppColors.navy),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFE2E8F0),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _searchField(),
            Expanded(
              child: allOthers.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No other conversations available.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTypography.family,
                            color: HomeAppColors.ink,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : filtered.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No matching conversations.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppTypography.family,
                            color: HomeAppColors.ink,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFE2E8F0),
                      ),
                      itemBuilder: (_, index) {
                        final target = filtered[index];
                        return _ConversationTile(
                          conversation: target,
                          actorKey: actorKey,
                          selected: _selectedIds.contains(target.id),
                          onTap: () => _toggleSelection(target.id),
                        );
                      },
                    ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: HomeAppColors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('send-to-submit-button'),
                  onPressed: canSend ? _sendSelected : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: HomeAppColors.navy,
                    foregroundColor: HomeAppColors.white,
                    disabledBackgroundColor: const Color(0xFFEEF0F8),
                    disabledForegroundColor:
                        HomeAppColors.navy.withValues(alpha: 0.4),
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: _sending
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: HomeAppColors.white,
                          ),
                        )
                      : Text(buttonLabel),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
