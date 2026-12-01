import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:messenger_mini/core/models.dart';

/// What the fake server returns.
enum FakeMode {
  /// A realistic set of conversations, people and messages.
  normal,

  /// No conversations, no other users, no messages.
  empty,

  /// Every list endpoint answers 500.
  error,
}

/// The signed-in user in every fixture.
const meJson = {
  'id': 1,
  'username': 'minhanh',
  'email': 'minhanh@example.com',
  'displayName': 'Trần Minh Anh',
  'avatarObjectKey': null,
  'avatarUrl': null,
  'lastSeenAt': null,
};

AppUser get fakeMe => AppUser.fromJson(meJson);

/// In-memory backend for widget and screenshot tests, served through
/// [MockClient] so the real [ApiClient] / [ChatStore] code runs unchanged.
class FakeBackend {
  FakeBackend({this.mode = FakeMode.normal, DateTime? now}) : now = now ?? DateTime.now();

  final FakeMode mode;
  final DateTime now;

  late final MockClient client = MockClient((req) async {
    requests.add(req);
    return _handle(req);
  });

  /// Every request the app sent, in order.
  final requests = <http.Request>[];

  /// Answer for `PUT` to the presigned R2 URL.
  int r2PutStatus = 200;

  String _at(Duration ago) => now.subtract(ago).toUtc().toIso8601String();

  Map<String, dynamic> _user(int id, String username, String name, {bool online = false, Duration? seen}) => {
        'id': id,
        'username': username,
        'displayName': name,
        'avatarUrl': null,
        'online': online,
        'lastSeenAt': seen == null ? null : _at(seen),
      };

  late final List<Map<String, dynamic>> users = mode != FakeMode.normal
      ? []
      : [
          _user(2, 'an.nguyen', 'Nguyễn Văn An', online: true),
          _user(3, 'binh.tran', 'Trần Thị Bình', online: true),
          _user(4, 'cuong.le', 'Lê Hoàng Cường', seen: const Duration(minutes: 5)),
          _user(5, 'dung.pham', 'Phạm Thu Dung', seen: const Duration(days: 2)),
          _user(6, 'em.vo', 'Võ Minh Em', online: true),
          _user(7, 'phuongthao', 'Nguyễn Hoàng Phương Thảo Nguyên Khang', seen: const Duration(hours: 3)),
        ];

  Map<String, dynamic> _member(int id, String username, String name) =>
      {'userId': id, 'username': username, 'displayName': name, 'avatarUrl': null, 'role': 'MEMBER'};

  static const _meMember = {'userId': 1, 'username': 'minhanh', 'displayName': 'Trần Minh Anh', 'avatarUrl': null};

  late final List<Map<String, dynamic>> conversations = mode != FakeMode.normal
      ? []
      : [
          {
            'id': 10,
            'type': 'DIRECT',
            'title': null,
            'updatedAt': _at(const Duration(minutes: 3)),
            'members': [_meMember, _member(2, 'an.nguyen', 'Nguyễn Văn An')],
          },
          {
            'id': 11,
            'type': 'GROUP',
            'title': 'Nhóm đồ án Mobile',
            'updatedAt': _at(const Duration(minutes: 40)),
            'members': [
              _meMember,
              _member(3, 'binh.tran', 'Trần Thị Bình'),
              _member(4, 'cuong.le', 'Lê Hoàng Cường'),
              _member(5, 'dung.pham', 'Phạm Thu Dung'),
            ],
          },
          {
            'id': 12,
            'type': 'DIRECT',
            'title': null,
            'updatedAt': _at(const Duration(hours: 2)),
            'members': [_meMember, _member(4, 'cuong.le', 'Lê Hoàng Cường')],
          },
          {
            'id': 13,
            'type': 'DIRECT',
            'title': null,
            'updatedAt': _at(const Duration(days: 1, hours: 2)),
            'members': [_meMember, _member(5, 'dung.pham', 'Phạm Thu Dung')],
          },
          {
            'id': 14,
            'type': 'DIRECT',
            'title': null,
            'updatedAt': _at(const Duration(days: 3)),
            'members': [_meMember, _member(7, 'phuongthao', 'Nguyễn Hoàng Phương Thảo Nguyên Khang')],
          },
        ];

  Map<String, dynamic> _msg(
    int id,
    int conv,
    int? sender,
    String name,
    Duration ago,
    String? content, {
    String type = 'TEXT',
    List<Map<String, dynamic>>? receipts,
    List<Map<String, dynamic>>? attachments,
  }) =>
      {
        'id': id,
        'conversationId': conv,
        'senderId': sender,
        'senderDisplayName': name,
        'type': type,
        'content': content,
        'createdAt': _at(ago),
        'receipts': receipts ?? const [],
        'attachments': attachments,
        'call': null,
      };

  Map<String, dynamic> _read(int userId, Duration ago) =>
      {'userId': userId, 'deliveredAt': _at(ago), 'readAt': _at(ago)};

  /// Newest first, like the API.
  late final Map<int, List<Map<String, dynamic>>> messages = mode != FakeMode.normal
      ? {}
      : {
          10: [
            _msg(110, 10, 2, 'Nguyễn Văn An', const Duration(minutes: 3), 'Tối nay đi ăn không? Mình đặt bàn rồi đó 😄'),
            _msg(109, 10, 2, 'Nguyễn Văn An', const Duration(minutes: 3, seconds: 20), 'À mà cậu xong phần giao diện chưa'),
            _msg(108, 10, 1, 'Trần Minh Anh', const Duration(minutes: 15), '👍',
                receipts: [_read(2, const Duration(minutes: 14))]),
            _msg(107, 10, 1, 'Trần Minh Anh', const Duration(minutes: 16),
                'Ok, mai mình gửi bản thiết kế mới cho cả nhóm xem trước nhé. Có gì góp ý sớm để kịp sửa.',
                receipts: [_read(2, const Duration(minutes: 14))]),
            _msg(106, 10, 1, 'Trần Minh Anh', const Duration(minutes: 16, seconds: 30), 'Đang làm nè',
                receipts: [_read(2, const Duration(minutes: 14))]),
            _msg(105, 10, 2, 'Nguyễn Văn An', const Duration(minutes: 17), 'Phần màn chat tới đâu rồi?'),
            _msg(104, 10, 2, 'Nguyễn Văn An', const Duration(days: 1, hours: 1), 'Ngủ ngon nha'),
            _msg(103, 10, 1, 'Trần Minh Anh', const Duration(days: 1, hours: 1, minutes: 5), 'Mình đi ngủ đây 😴',
                receipts: [_read(2, const Duration(days: 1, hours: 1))]),
            _msg(102, 10, 2, 'Nguyễn Văn An', const Duration(days: 1, hours: 1, minutes: 6), 'Hôm nay họp vui ghê'),
            _msg(101, 10, null, '', const Duration(days: 2), 'An đã tạo cuộc trò chuyện', type: 'SYSTEM'),
          ],
          11: [
            _msg(210, 11, 3, 'Trần Thị Bình', const Duration(minutes: 40), null,
                type: 'FILE', attachments: [{'originalName': 'bao-cao-tuan-12.pdf'}]),
            _msg(209, 11, 4, 'Lê Hoàng Cường', const Duration(minutes: 41), 'Mọi người xem giúp mình phần API nhé'),
            _msg(208, 11, 4, 'Lê Hoàng Cường', const Duration(minutes: 41, seconds: 10), 'Mình vừa đẩy code lên'),
            _msg(207, 11, 1, 'Trần Minh Anh', const Duration(minutes: 50), 'Chiều nay 3h họp nha cả nhà',
                receipts: [_read(3, const Duration(minutes: 45)), _read(4, const Duration(minutes: 44))]),
          ],
          12: [
            _msg(310, 12, 1, 'Trần Minh Anh', const Duration(hours: 2), 'Hẹn mai nhé',
                receipts: [_read(4, const Duration(hours: 1))]),
          ],
          13: [
            _msg(410, 13, 5, 'Phạm Thu Dung', const Duration(days: 1, hours: 2), null,
                type: 'IMAGE', attachments: [{'originalName': 'anh.jpg'}],
                receipts: [_read(1, const Duration(days: 1))]),
          ],
          14: [
            _msg(510, 14, 7, 'Nguyễn Hoàng Phương Thảo Nguyên Khang', const Duration(days: 3), null,
                type: 'CALL', receipts: [_read(1, const Duration(days: 3))]),
          ],
        };

  /// The conversation as the chat screen receives it.
  Conversation conversation(int id) =>
      Conversation.fromJson(conversations.firstWhere((c) => c['id'] == id));

  Future<http.Response> _handle(http.Request req) async {
    final path = req.url.path;
    if (req.url.host == 'r2.example.com') return http.Response('', r2PutStatus);
    if (req.method == 'POST' && path == '/api/v1/auth/password/forgot') return http.Response('', 202);
    if (req.method == 'POST' && path == '/api/v1/auth/password/reset') {
      final token = (jsonDecode(req.body) as Map<String, dynamic>)['token'];
      return token == 'good-token'
          ? http.Response('', 204)
          : _json(400, {'code': 'INVALID_RESET_TOKEN', 'message': 'invalid'});
    }
    if (req.method == 'POST' && path == '/api/v1/files') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      return _json(201, {
        'fileId': 99,
        'objectKey': 'messenger/u1/new-avatar.jpg',
        'originalName': body['originalName'],
        'mimeType': body['mimeType'],
        'sizeBytes': body['sizeBytes'],
        'uploadUrl': 'https://r2.example.com/bucket/messenger/u1/new-avatar.jpg?sig=1',
        'uploadUrlExpiresInSeconds': 900,
      });
    }
    if (req.method == 'PATCH' && path == '/api/v1/users/me/profile') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final key = body['avatarObjectKey'] as String?;
      return _json(200, {
        ...meJson,
        'displayName': body['displayName'],
        'avatarObjectKey': (key == null || key.isEmpty) ? null : key,
      });
    }
    if (mode == FakeMode.error && req.method == 'GET' && path != '/api/v1/users/me') {
      return _json(500, {'code': 'INTERNAL_ERROR', 'message': 'boom'});
    }
    final parts = path.split('/'); // ['', 'api', 'v1', ...]
    if (path == '/api/v1/users/me') return _json(200, meJson);
    if (path == '/api/v1/users') return _json(200, users);
    if (path == '/api/v1/conversations') {
      return _json(200, conversations.map((c) => {'id': c['id'], 'type': c['type'], 'title': c['title']}).toList());
    }
    if (parts.length == 5 && parts[3] == 'conversations') {
      final id = int.parse(parts[4]);
      return _json(200, conversations.firstWhere((c) => c['id'] == id));
    }
    if (parts.length == 6 && parts[3] == 'conversations' && parts[5] == 'messages') {
      final id = int.parse(parts[4]);
      final size = int.tryParse(req.url.queryParameters['size'] ?? '') ?? 30;
      final page = int.tryParse(req.url.queryParameters['page'] ?? '') ?? 0;
      final all = messages[id] ?? const [];
      final slice = all.skip(page * size).take(size).toList();
      return _json(200, {'messages': slice, 'hasNext': (page + 1) * size < all.length});
    }
    return _json(404, {'code': 'NOT_FOUND', 'message': 'not found'});
  }

  static http.Response _json(int status, Object body) => http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
}
