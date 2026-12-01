import 'dart:async';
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
  FakeBackend({this.mode = FakeMode.normal, DateTime? now, this.longHistory = 0}) : now = now ?? DateTime.now();

  /// Extra direct conversation 15 with this many text messages, for paging tests.
  final int longHistory;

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

  /// When set, `PUT` to R2 waits for it (uploads stay "in progress").
  Completer<void>? holdUpload;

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
          if (longHistory > 0)
            {
              'id': 15,
              'type': 'DIRECT',
              'title': null,
              'updatedAt': _at(Duration.zero),
              'members': [_meMember, _member(2, 'an.nguyen', 'Nguyễn Văn An')],
            },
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
    Map<String, dynamic>? call,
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
        'call': call,
      };

  Map<String, dynamic> _call(int caller, String status, {String type = 'VOICE', int? duration, bool group = false, int joined = 2}) => {
        'callId': caller * 100 + (duration ?? 0),
        'callType': type,
        'status': status,
        'callerId': caller,
        'startedAt': _at(const Duration(days: 1)),
        'durationSeconds': duration,
        'groupCall': group,
        'joinedCount': joined,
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
            _msg(210, 11, 3, 'Trần Thị Bình', const Duration(minutes: 40), null, type: 'FILE', attachments: [
              {'id': 2, 'fileId': 2, 'attachmentType': 'FILE', 'mimeType': 'application/pdf', 'originalName': 'bao-cao-tuan-12-nhom-do-an-mobile.pdf', 'sizeBytes': 1572864},
            ]),
            _msg(209, 11, 4, 'Lê Hoàng Cường', const Duration(minutes: 41), 'Mọi người xem giúp mình phần API nhé'),
            _msg(208, 11, 4, 'Lê Hoàng Cường', const Duration(minutes: 41, seconds: 10), 'Mình vừa đẩy code lên'),
            _msg(207, 11, 1, 'Trần Minh Anh', const Duration(minutes: 50), 'Chiều nay 3h họp nha cả nhà',
                receipts: [_read(3, const Duration(minutes: 45)), _read(4, const Duration(minutes: 44))]),
            _msg(206, 11, 5, 'Phạm Thu Dung', const Duration(hours: 2), null,
                type: 'CALL', call: _call(5, 'MISSED', group: true)),
            _msg(205, 11, 5, 'Phạm Thu Dung', const Duration(hours: 2, minutes: 1), 'Ai rảnh gọi nhóm chút không?'),
            _msg(204, 11, 3, 'Trần Thị Bình', const Duration(hours: 3), null, type: 'IMAGE', attachments: [
              {'id': 1, 'fileId': 1, 'attachmentType': 'IMAGE', 'mimeType': 'image/jpeg', 'originalName': 'so-do.jpg', 'sizeBytes': 182000},
            ]),
            _msg(212, 11, 3, 'Trần Thị Bình', const Duration(hours: 3, minutes: 1), null, type: 'IMAGE', attachments: [
              {'id': 4, 'fileId': 4, 'attachmentType': 'IMAGE', 'mimeType': 'image/png', 'originalName': 'phong-canh.png', 'sizeBytes': 240000},
            ]),
            _msg(211, 11, 5, 'Phạm Thu Dung', const Duration(hours: 4), null, type: 'FILE', attachments: [
              {'id': 6, 'fileId': 6, 'attachmentType': 'FILE', 'mimeType': 'text/plain', 'originalName': 'bien-ban-hop-nhom-do-an-mobile-tuan-12-ban-cuoi-cung-da-sua-lan-3.txt', 'sizeBytes': 5321},
            ]),
            _msg(203, 11, 1, 'Trần Minh Anh', const Duration(days: 1), null,
                type: 'CALL', call: _call(1, 'ENDED', type: 'VIDEO', duration: 754, group: true, joined: 3)),
            _msg(202, 11, null, '', const Duration(days: 2), 'Trần Minh Anh đã tạo nhóm "Nhóm đồ án Mobile"', type: 'SYSTEM'),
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
                type: 'CALL', call: _call(7, 'MISSED'), receipts: [_read(1, const Duration(days: 3))]),
          ],
          if (longHistory > 0)
            15: [
              for (var i = longHistory; i >= 1; i--)
                _msg(1000 + i, 15, i.isEven ? 1 : 2, i.isEven ? 'Trần Minh Anh' : 'Nguyễn Văn An',
                    Duration(minutes: (longHistory - i) * 3), 'Tin số $i'),
            ],
        };

  /// Calls `GET /calls/active` reports as still ringing for me.
  List<Map<String, dynamic>> ringingCalls = [];

  /// Running calls `GET /calls/active` reports I can join.
  List<Map<String, dynamic>> joinableCalls = [];

  /// A group call in [conversation]: [people] maps user id → participant state.
  Map<String, dynamic> groupCallJson(
    int id, {
    int conversation = 11,
    int caller = 2,
    required Map<int, String> people,
    bool video = false,
    String status = 'ACCEPTED',
  }) =>
      {
        'id': id,
        'conversationId': conversation,
        'callerId': caller,
        'calleeId': null,
        'callType': video ? 'VIDEO' : 'VOICE',
        'status': status,
        'agoraChannelName': 'call-$conversation-group',
        'startedAt': _at(const Duration(minutes: 3)),
        'answeredAt': status == 'RINGING' ? null : _at(const Duration(minutes: 2)),
        'endedAt': null,
        'groupCall': true,
        'participants': [
          for (final e in people.entries) {..._person(e.key), 'state': e.value},
        ],
      };

  Map<String, dynamic> _person(int id) {
    final u = id == 1 ? meJson : users.firstWhere((u) => u['id'] == id, orElse: () => _user(id, 'u$id', 'Người $id'));
    return {'userId': id, 'username': u['username'], 'displayName': u['displayName'], 'avatarUrl': null};
  }

  /// A call between [caller] and [callee] in conversation 10 (or [conversation]).
  Map<String, dynamic> callJson(
    int id, {
    required int caller,
    required int callee,
    bool video = false,
    String status = 'RINGING',
    Duration ago = Duration.zero,
    Duration? talk,
    int conversation = 10,
    String calleeState = 'INVITED',
  }) =>
      {
        'id': id,
        'conversationId': conversation,
        'callerId': caller,
        'calleeId': callee,
        'callType': video ? 'VIDEO' : 'VOICE',
        'status': status,
        'agoraChannelName': 'call-$conversation-test',
        'startedAt': _at(ago),
        'answeredAt': talk == null ? null : _at(ago - const Duration(seconds: 5)),
        'endedAt': talk == null ? (status == 'RINGING' ? null : _at(ago - const Duration(seconds: 45))) : _at(ago - const Duration(seconds: 5) - talk),
        'groupCall': false,
        'participants': [
          {..._person(caller), 'state': 'JOINED'},
          {..._person(callee), 'state': calleeState},
        ],
      };

  /// `GET /calls`, newest first.
  late List<Map<String, dynamic>> callHistory = mode != FakeMode.normal
      ? []
      : [
          callJson(61, caller: 2, callee: 1, status: 'MISSED', ago: const Duration(minutes: 20), calleeState: 'MISSED'),
          callJson(60, caller: 1, callee: 4, video: true, status: 'ENDED', ago: const Duration(hours: 2), talk: const Duration(minutes: 12, seconds: 34), calleeState: 'LEFT'),
          callJson(59, caller: 1, callee: 3, status: 'MISSED', ago: const Duration(days: 1, hours: 3), calleeState: 'MISSED'),
          callJson(58, caller: 5, callee: 1, video: true, status: 'ENDED', ago: const Duration(days: 1, hours: 5), talk: const Duration(seconds: 45), calleeState: 'LEFT'),
          callJson(57, caller: 7, callee: 1, status: 'REJECTED', ago: const Duration(days: 4), calleeState: 'DECLINED'),
        ];

  /// The conversation as the chat screen receives it.
  Conversation conversation(int id) =>
      Conversation.fromJson(conversations.firstWhere((c) => c['id'] == id));

  Future<http.Response> _handle(http.Request req) async {
    final path = req.url.path;
    final parts = path.split('/'); // ['', 'api', 'v1', ...]
    if (req.url.host == 'r2.example.com') {
      if (req.method == 'GET') return http.Response('file-bytes', 200);
      await holdUpload?.future;
      return http.Response('', r2PutStatus);
    }
    if (req.method == 'GET' && parts.length == 6 && parts[3] == 'files' && parts[5] == 'download') {
      final id = int.parse(parts[4]);
      return _json(200, {
        'fileId': id,
        'downloadUrl': 'https://r2.example.com/files/$id',
        'downloadUrlExpiresInSeconds': 900,
      });
    }
    if (req.method == 'POST' && parts.length == 6 && parts[3] == 'conversations' && parts[5] == 'attachments') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final msg = _msg(5000 + (body['fileId'] as int), int.parse(parts[4]), 1, 'Trần Minh Anh', Duration.zero, null,
          type: body['type'] as String,
          attachments: [
            {'id': 1, 'fileId': body['fileId'], 'attachmentType': body['type'], 'mimeType': 'image/jpeg', 'originalName': 'new.jpg', 'sizeBytes': 4},
          ]);
      return _json(200, msg);
    }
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
    // ── Calls ──
    if (path == '/api/v1/calls/active') return _json(200, {'ringing': ringingCalls, 'joinable': joinableCalls});
    if (req.method == 'GET' && path == '/api/v1/calls') {
      return _json(200, {'calls': callHistory, 'page': 0, 'size': 50, 'totalElements': callHistory.length, 'totalPages': 1, 'hasNext': false});
    }
    if (req.method == 'POST' && path == '/api/v1/calls') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final video = body['callType'] == 'VIDEO';
      final callee = body['calleeId'] as int?;
      if (callee == null) {
        // Group chat: every other member is rung.
        final convId = body['conversationId'] as int;
        final conv = conversations.firstWhere((c) => c['id'] == convId);
        final members = [for (final m in conv['members'] as List) (m as Map<String, dynamic>)['userId'] as int];
        return _json(200, groupCallJson(78, conversation: convId, caller: 1, video: video, status: 'RINGING', people: {
          for (final id in members) id: id == 1 ? 'JOINED' : 'INVITED',
        }));
      }
      return _json(200, callJson(77, caller: 1, callee: callee, video: video));
    }
    if (req.method == 'POST' && parts.length == 6 && parts[3] == 'calls') {
      final id = int.parse(parts[4]);
      final action = parts[5];
      if (action == 'token') {
        return _json(200, {'callId': id, 'agoraChannelName': 'call-10-test', 'token': '007test', 'appId': 'app', 'uid': 1, 'expiresInSeconds': 600});
      }
      final running = joinableCalls.where((c) => c['id'] == id).firstOrNull;
      if (action == 'join' && running != null) {
        joinableCalls.remove(running);
        final people = [for (final p in running['participants'] as List) Map<String, dynamic>.from(p as Map)]
          ..removeWhere((p) => p['userId'] == 1)
          ..add({..._person(1), 'state': 'JOINED'});
        return _json(200, {...running, 'participants': people});
      }
      if (action == 'invite') {
        final ids = ((jsonDecode(req.body) as Map<String, dynamic>)['userIds'] as List).cast<int>();
        final base = id == 77
            ? callJson(77, caller: 1, callee: 2, status: 'ACCEPTED', calleeState: 'JOINED')
            : groupCallJson(id, caller: 1, people: {1: 'JOINED', 2: 'JOINED'});
        return _json(200, {
          ...base,
          // A 1-to-1 call moves to a new group chat.
          if (id == 77) 'conversationId': 21,
          'participants': [...base['participants'] as List, for (final u in ids) {..._person(u), 'state': 'INVITED'}],
        });
      }
      final status = {'accept': 'ACCEPTED', 'reject': 'REJECTED', 'cancel': 'CANCELLED', 'end': 'ENDED', 'video': 'ACCEPTED'}[action] ?? 'RINGING';
      return _json(200, {...callJson(id, caller: id == 77 ? 1 : 2, callee: id == 77 ? 2 : 1), 'status': status});
    }
    if (req.method == 'POST' && path == '/api/v1/conversations/group') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final ids = (body['memberIds'] as List).cast<int>();
      final created = {
        'id': 20,
        'type': 'GROUP',
        'title': body['title'],
        'members': [
          {..._meMember, 'role': 'OWNER'},
          for (final u in users.where((u) => ids.contains(u['id'])))
            _member(u['id'] as int, u['username'] as String, u['displayName'] as String),
        ],
      };
      conversations.insert(0, created);
      return _json(200, created);
    }
    if (req.method == 'POST' && parts.length == 6 && parts[3] == 'conversations' && parts[5] == 'members') {
      final id = int.parse(parts[4]);
      final conv = conversations.firstWhere((c) => c['id'] == id);
      final ids = ((jsonDecode(req.body) as Map<String, dynamic>)['userIds'] as List).cast<int>();
      final members = [...(conv['members'] as List).cast<Map<String, dynamic>>()];
      for (final u in users.where((u) => ids.contains(u['id']))) {
        members.add(_member(u['id'] as int, u['username'] as String, u['displayName'] as String));
      }
      conv['members'] = members;
      return _json(200, conv);
    }
    if (path == '/api/v1/users/search') {
      final q = (req.url.queryParameters['q'] ?? '').toLowerCase();
      return _json(200, [
        ...users.where((u) => '${u['displayName']} ${u['username']}'.toLowerCase().contains(q)),
        if ('trần minh anh minhanh'.contains(q)) {...meJson, 'online': true},
      ]);
    }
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
