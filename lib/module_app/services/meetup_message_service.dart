import '../services/chat_service.dart';

/// Checkout chat is best-effort: failure must never undo a confirmed order.
typedef MeetupSender =
    Future<bool> Function({
      required String sellerRef,
      required String sellerName,
      required int orderId,
      required String firstItemName,
      required String spot,
      String note,
    });

String formatMeetupMessage({
  required int orderId,
  required String firstItemName,
  required String spot,
  String note = '',
}) {
  final text = StringBuffer(
    'Meet-up for order #$orderId · $firstItemName\nSpot: $spot',
  );
  if (note.trim().isNotEmpty) text.write('\n${note.trim()}');
  return text.toString();
}

class MeetupMessageService {
  /// Test-only override; reset after each test. No production caller sets this.
  static MeetupSender? testSender;

  static Future<bool> sendMeetupMessage({
    required String sellerRef,
    required String sellerName,
    required int orderId,
    required String firstItemName,
    required String spot,
    String note = '',
  }) async {
    if (sellerRef.trim().isEmpty || orderId <= 0 || spot.trim().isEmpty) {
      return false;
    }
    try {
      if (testSender != null) {
        return await testSender!(
          sellerRef: sellerRef,
          sellerName: sellerName,
          orderId: orderId,
          firstItemName: firstItemName,
          spot: spot,
          note: note,
        );
      }
      final chat = ChatService.instance;
      if (!await chat.initialize()) return false;
      final conversation = await chat.createConversation(
        participantActorKey: sellerRef,
        participantDisplayName: sellerName,
        contextKey: 'order:$orderId',
      );
      await chat.sendMessage(
        conversation.id,
        formatMeetupMessage(
          orderId: orderId,
          firstItemName: firstItemName,
          spot: spot,
          note: note,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
