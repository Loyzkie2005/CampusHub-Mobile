part of '../../screens/messages_screen.dart';

/// Presentation state for [MessagesPage]. Django remains authoritative.
class MessagesPageController extends CampusScreenController {
  MessagesPageController(this._readWidget);
  final MessagesPage Function() _readWidget;
  MessagesPage get widget => _readWidget();
  bool _loading = true;
  String? _error;
  String _tab = 'all';

  void setTab(String tab) {
    if (_tab == tab) return;
    change(() => _tab = tab);
  }
}

/// Presentation state for [ChatConversationScreen]. Django remains authoritative.
class ChatConversationScreenController extends CampusScreenController {
  ChatConversationScreenController(this._readWidget);
  final ChatConversationScreen Function() _readWidget;
  ChatConversationScreen get widget => _readWidget();
  final List<ChatMessage> _messages = [];
  final Set<String> _hiddenMessageKeys = <String>{};
  final Set<String> _expandedTimeKeys = <String>{};
  ChatMessage? _replyingTo;
  int _clearedUpToId = 0;
  DateTime? _clearedAt;
  bool _loading = true;
  bool _sending = false;
  bool _typingActive = false;
  bool _remoteTyping = false;
  String _remoteTypingName = '';
  int _peerLastReadId = 0;
  String? _error;
}
