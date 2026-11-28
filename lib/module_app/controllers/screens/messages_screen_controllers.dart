part of '../../screens/messages_screen.dart';

/// Presentation state for [MessagesPage]. Django remains authoritative.
class MessagesPageController extends CampusScreenController {
  MessagesPageController(this._readWidget);
  final MessagesPage Function() _readWidget;
  MessagesPage get widget => _readWidget();
  bool _loading = true;
  String? _error;
}

/// Presentation state for [ChatConversationScreen]. Django remains authoritative.
class ChatConversationScreenController extends CampusScreenController {
  ChatConversationScreenController(this._readWidget);
  final ChatConversationScreen Function() _readWidget;
  ChatConversationScreen get widget => _readWidget();
  final List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _typingActive = false;
  bool _remoteTyping = false;
  String _remoteTypingName = '';
  int _peerLastReadId = 0;
  String? _error;
}
