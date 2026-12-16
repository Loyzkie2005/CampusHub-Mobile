import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../controllers/session_controller.dart';

class InboxSession {
  const InboxSession(this.userId, this.token);
  final int userId;
  final String token;

  static Future<InboxSession> capture() async {
    final user = await SessionController.instance.loadUser();
    final token = await SessionController.instance.loadChatToken();
    if (user == null ||
        token == null ||
        token.isEmpty ||
        SessionController.instance.user?.id != user.id) {
      throw const InboxException('Sign in to view notifications.');
    }
    return InboxSession(user.id, token);
  }

  Future<void> verify() async {
    final current = await capture();
    if (current.userId != userId || current.token != token) {
      throw const InboxException('Your session changed. Reopen notifications.');
    }
  }
}

class InboxException implements Exception {
  const InboxException(this.message);
  final String message;
}

class InboxNotice {
  const InboxNotice({
    required this.id,
    required this.kind,
    required this.targetId,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.imageUrl,
  });
  final int id;
  final String kind, targetId, title, body;
  final DateTime createdAt;
  final bool read;
  final String? imageUrl;

  static String? _normalizeImageUrl(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return trimmed;
    }
    final prefix = ApiConfig.effectiveBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return trimmed.startsWith('/') ? '$prefix$trimmed' : '$prefix/$trimmed';
  }

  factory InboxNotice.fromJson(Map<String, dynamic> json) => InboxNotice(
    id: json['id'] as int,
    kind: json['kind'] as String,
    targetId: json['target_id'] as String,
    title: json['title'] as String,
    body: json['body'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    read: json['read'] as bool,
    imageUrl: _normalizeImageUrl(json['image_url']),
  );
}

class InboxPageData {
  const InboxPageData({
    required this.notices,
    required this.unreadCount,
    required this.latestId,
    this.nextBefore,
  });
  final List<InboxNotice> notices;
  final int unreadCount, latestId;
  final int? nextBefore;
}

class NotificationInboxApi {
  const NotificationInboxApi({this.client});
  final http.Client? client;

  Future<Map<String, dynamic>> _request(
    InboxSession session, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    await session.verify();
    final uri = Uri.parse(
      '${ApiConfig.mobileApi}/notifications/',
    ).replace(queryParameters: query);
    final connection = client ?? http.Client();
    try {
      final headers = {
        'Authorization': 'Bearer ${session.token}',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };
      final response =
          await (body == null
                  ? connection.get(uri, headers: headers)
                  : connection.post(
                      uri,
                      headers: headers,
                      body: jsonEncode(body),
                    ))
              .timeout(const Duration(seconds: 12));
      await session.verify();
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const InboxException('Sign in again to view notifications.');
      }
      if (response.statusCode != 200) {
        throw const InboxException('Unable to load notifications. Try again.');
      }
      return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } on InboxException {
      rethrow;
    } catch (_) {
      throw const InboxException('Unable to connect. Try again.');
    } finally {
      if (client == null) connection.close();
    }
  }

  Future<InboxPageData> load(
    InboxSession session, {
    bool unread = false,
    int? before,
  }) async {
    final data = await _request(
      session,
      query: {
        if (unread) 'unread': '1',
        if (before != null) 'before': '$before',
      },
    );
    if (data['recipient_id'] != session.userId) {
      throw const InboxException('Your session changed. Reopen notifications.');
    }
    return InboxPageData(
      notices: (data['notifications'] as List)
          .map(
            (row) =>
                InboxNotice.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(),
      unreadCount: data['unread_count'] as int,
      latestId: data['latest_id'] as int,
      nextBefore: data['next_before'] as int?,
    );
  }

  Future<void> markRead(InboxSession session, int id) async {
    await _request(session, body: {'action': 'read', 'id': id});
  }

  Future<void> markAll(InboxSession session, int through) async {
    await _request(session, body: {'action': 'read_all', 'through': through});
  }

  Future<void> deleteNotice(InboxSession session, int id) async {
    await _request(session, body: {'action': 'delete', 'id': id});
  }

  Future<void> markManyRead(InboxSession session, List<int> ids) async {
    if (ids.isEmpty) return;
    await _request(session, body: {'action': 'read_many', 'ids': ids});
  }

  Future<void> deleteMany(InboxSession session, List<int> ids) async {
    if (ids.isEmpty) return;
    await _request(session, body: {'action': 'delete_many', 'ids': ids});
  }
}
