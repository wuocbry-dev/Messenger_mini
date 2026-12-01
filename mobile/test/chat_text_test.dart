import 'package:flutter_test/flutter_test.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/chat/chat_text.dart';

const me = 1;
const other = 2;

MessageCall _call({
  String status = 'ENDED',
  String type = 'VOICE',
  int caller = me,
  int? duration,
  bool group = false,
  int joined = 2,
}) =>
    MessageCall(
      callId: 1,
      callType: type,
      status: status,
      callerId: caller,
      durationSeconds: duration,
      groupCall: group,
      joinedCount: joined,
    );

Map<String, dynamic> _member(int id, String name) => {'userId': id, 'username': 'u$id', 'displayName': name};

ChatMessage _msg(int id, DateTime at, {int? sender = other, String type = 'TEXT', String? content = 'hi', MessageCall? call}) =>
    ChatMessage(
      id: id,
      conversationId: 1,
      senderId: sender,
      senderDisplayName: 'Nguyễn Văn An',
      type: type,
      content: content,
      createdAt: at,
      receipts: {},
      call: call,
    );

void main() {
  group('formatCallDuration', () {
    test('seconds, minutes, hours', () {
      expect(formatCallDuration(0), '0 giây');
      expect(formatCallDuration(45), '45 giây');
      expect(formatCallDuration(60), '1 phút');
      expect(formatCallDuration(192), '3 phút 12 giây');
      expect(formatCallDuration(3600), '1 giờ');
      expect(formatCallDuration(3900), '1 giờ 5 phút');
      expect(formatCallDuration(-5), '0 giây');
    });
  });

  group('describeCallMessage', () {
    // Every status × caller/callee × voice/video × direct/group.
    const statuses = ['ENDED', 'MISSED', 'CANCELLED', 'REJECTED', 'FAILED'];
    for (final status in statuses) {
      for (final iCalled in [true, false]) {
        for (final video in [false, true]) {
          for (final group in [false, true]) {
            final label = '$status ${iCalled ? 'caller' : 'callee'} ${video ? 'video' : 'voice'} ${group ? 'group' : 'direct'}';
            test(label, () {
              final call = _call(
                status: status,
                type: video ? 'VIDEO' : 'VOICE',
                caller: iCalled ? me : other,
                duration: status == 'ENDED' ? 192 : null,
                group: group,
                joined: group ? 4 : 2,
              );
              final t = describeCallMessage(call, me);
              final kind = video ? 'video' : 'thoại';
              final name = group ? 'Cuộc gọi nhóm $kind' : 'Cuộc gọi $kind';
              expect(t.video, video);

              switch (status) {
                case 'ENDED':
                  expect(t.title, name);
                  expect(t.detail, group ? '3 phút 12 giây · 4 người' : '3 phút 12 giây');
                  expect(t.missed, isFalse);
                case 'MISSED':
                case 'CANCELLED':
                  if (iCalled) {
                    expect(t.title, name);
                    expect(t.detail, status == 'MISSED' ? 'Không trả lời' : 'Đã hủy');
                    expect(t.missed, isFalse);
                  } else {
                    expect(t.title, '$name bị nhỡ');
                    expect(t.detail, isEmpty);
                    expect(t.missed, isTrue);
                  }
                case 'REJECTED':
                  expect(t.title, name);
                  expect(t.detail, 'Đã từ chối');
                  expect(t.missed, isFalse);
                default:
                  expect(t.title, name);
                  expect(t.detail, 'Cuộc gọi không thành công');
                  expect(t.missed, isFalse);
              }
            });
          }
        }
      }
    }

    test('ended call without talk time and a 2-person group call add nothing', () {
      expect(describeCallMessage(_call(), me).detail, isEmpty);
      expect(describeCallMessage(_call(group: true, joined: 2, duration: 30), me).detail, '30 giây');
    });

    test('preview joins title and detail', () {
      expect(callPreview(_call(status: 'MISSED'), me), 'Cuộc gọi thoại · Không trả lời');
      expect(callPreview(_call(status: 'MISSED', caller: other, type: 'VIDEO'), me), 'Cuộc gọi video bị nhỡ');
    });
  });

  group('conversation title (conversationName.ts)', () {
    Conversation conv(String type, List<Map<String, dynamic>> members, {String? title}) =>
        Conversation.fromJson({'id': 7, 'type': type, 'title': title, 'members': members});

    test('title wins when set', () {
      expect(conv('GROUP', [_member(1, 'Me')], title: '  Đồ án  ').displayTitle(me), 'Đồ án');
    });

    test('direct: the other person', () {
      expect(conv('DIRECT', [_member(1, 'Me'), _member(2, 'An')]).displayTitle(me), 'An');
    });

    test('group without title: up to 3 names, then +n', () {
      final members = [_member(1, 'Me'), _member(2, 'An'), _member(3, 'Bình'), _member(4, 'Cường')];
      expect(conv('GROUP', members).displayTitle(me), 'An, Bình, Cường');
      expect(conv('GROUP', [...members, _member(5, 'Dung'), _member(6, 'Em')]).displayTitle(me), 'An, Bình, Cường +2');
    });

    test('blank title falls back to names; nobody else falls back to a label', () {
      expect(conv('GROUP', [_member(1, 'Me'), _member(2, 'An'), _member(3, 'Bình')], title: '   ').displayTitle(me),
          'An, Bình');
      expect(conv('GROUP', [_member(1, 'Me')]).displayTitle(me), 'Nhóm chat');
      expect(conv('DIRECT', []).displayTitle(me), 'Cuộc trò chuyện 7');
    });
  });

  group('typingLabel', () {
    test('one, two, many', () {
      expect(typingLabel([]), 'Đang soạn tin…');
      expect(typingLabel(['An']), 'An đang soạn tin…');
      expect(typingLabel(['An', 'Bình']), 'An và Bình đang soạn tin…');
      expect(typingLabel(['An', 'Bình', 'Cường']), 'An và 2 người khác đang soạn tin…');
    });
  });

  group('messagePreview', () {
    final direct = Conversation.fromJson({'id': 1, 'type': 'DIRECT', 'members': [_member(1, 'Me'), _member(2, 'An')]});
    final group = Conversation.fromJson({'id': 1, 'type': 'GROUP', 'members': [_member(1, 'Me'), _member(2, 'An')]});
    final t = DateTime(2026, 12, 1);

    test('mine, theirs, group sender', () {
      expect(messagePreview(_msg(1, t, sender: me), direct, me), 'Bạn: hi');
      expect(messagePreview(_msg(1, t), direct, me), 'hi');
      expect(messagePreview(_msg(1, t), group, me, shortName: (n) => n.split(' ').last), 'An: hi');
    });

    test('calls are worded per viewer without a sender prefix', () {
      final call = _msg(1, t, sender: other, type: 'CALL', content: null, call: _call(status: 'MISSED', caller: other));
      expect(messagePreview(call, direct, me), 'Cuộc gọi thoại bị nhỡ');
      final mine = _msg(1, t, sender: me, type: 'CALL', content: null, call: _call(status: 'MISSED'));
      expect(messagePreview(mine, direct, me), 'Cuộc gọi thoại · Không trả lời');
    });

    test('system text as is', () {
      expect(messagePreview(_msg(1, t, sender: null, type: 'SYSTEM', content: 'An đã thêm Bình'), group, me),
          'An đã thêm Bình');
    });
  });

  group('mergeNewestFirst', () {
    final t = DateTime(2026, 12, 1, 10);

    test('appends an older page and drops a message already received live', () {
      final current = [_msg(5, t.add(const Duration(minutes: 5))), _msg(4, t.add(const Duration(minutes: 4)))];
      // The next page overlaps: message 4 shifted onto it when 5 arrived.
      final older = [_msg(4, t.add(const Duration(minutes: 4))), _msg(3, t.add(const Duration(minutes: 3))), _msg(2, t)];
      expect(mergeNewestFirst(current, older).map((m) => m.id), [5, 4, 3, 2]);
    });

    test('a live message newer than the page goes first; same time sorts by id', () {
      final page = [_msg(2, t), _msg(1, t)];
      expect(mergeNewestFirst(page, [_msg(3, t)]).map((m) => m.id), [3, 2, 1]);
      expect(mergeNewestFirst([], [_msg(1, t), _msg(9, t.add(const Duration(seconds: 1)))]).map((m) => m.id), [9, 1]);
    });

    test('the server copy replaces the cached one', () {
      final cached = _msg(1, t, content: 'old');
      final fresh = _msg(1, t, content: 'new');
      expect(mergeNewestFirst([cached], [fresh]).single.content, 'new');
    });
  });

  test('MessageResponse with a call and attachments', () {
    final m = ChatMessage.fromJson({
      'id': 1,
      'conversationId': 1,
      'senderId': 2,
      'type': 'CALL',
      'createdAt': '2026-12-01T10:00:00',
      'call': {
        'callId': 9,
        'callType': 'VIDEO',
        'status': 'ENDED',
        'callerId': 2,
        'startedAt': '2026-12-01T09:57:00',
        'durationSeconds': 125,
        'groupCall': false,
        'joinedCount': 2,
      },
      'attachments': [
        {'id': 3, 'fileId': 4, 'attachmentType': 'FILE', 'mimeType': 'application/pdf', 'originalName': 'a.pdf', 'sizeBytes': 2048},
      ],
    });
    expect(m.call!.video, isTrue);
    expect(m.call!.durationSeconds, 125);
    expect(m.attachments.single.sizeBytes, 2048);
    expect(m.attachments.single.isImage, isFalse);
    expect(m.preview, '📹 Cuộc gọi video');
  });
}
