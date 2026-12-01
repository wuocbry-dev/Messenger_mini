import 'package:flutter_test/flutter_test.dart';

import 'package:messenger_mini/core/models.dart';

Map<String, dynamic> _message([Map<String, dynamic> extra = const {}]) => {
      'id': 7,
      'conversationId': 3,
      'senderId': 2,
      'senderDisplayName': 'An',
      'type': 'TEXT',
      'content': 'xin chào',
      'createdAt': '2026-12-01T08:30:00',
      ...extra,
    };

void main() {
  group('parseDate', () {
    test('reads a LocalDateTime without an offset as UTC', () {
      final d = parseDate('2026-12-01T08:30:00')!;
      expect(d.toUtc(), DateTime.utc(2026, 12, 1, 8, 30));
      expect(d.isUtc, isFalse, reason: 'returned in local time for display');
    });

    test('keeps an explicit offset', () {
      expect(parseDate('2026-12-01T15:30:00+07:00')!.toUtc(), DateTime.utc(2026, 12, 1, 8, 30));
      expect(parseDate('2026-12-01T08:30:00Z')!.toUtc(), DateTime.utc(2026, 12, 1, 8, 30));
    });

    test('returns null for missing or invalid values', () {
      expect(parseDate(null), isNull);
      expect(parseDate(''), isNull);
      expect(parseDate(42), isNull);
      expect(parseDate('not a date'), isNull);
    });
  });

  group('MessageResponse parsing', () {
    test('attachments and call set to null', () {
      final m = ChatMessage.fromJson(_message({'attachments': null, 'call': null, 'receipts': null}));
      expect(m.id, 7);
      expect(m.attachmentNames, isEmpty);
      expect(m.receipts, isEmpty);
      expect(m.preview, 'xin chào');
      expect(m.createdAt.toUtc(), DateTime.utc(2026, 12, 1, 8, 30));
    });

    test('attachments, call and receipts fields missing', () {
      final m = ChatMessage.fromJson(_message());
      expect(m.attachmentNames, isEmpty);
      expect(m.receipts, isEmpty);
      expect(m.content, 'xin chào');
    });

    test('file message uses the first attachment name in its preview', () {
      final m = ChatMessage.fromJson(_message({
        'type': 'FILE',
        'content': null,
        'attachments': [
          {'originalName': 'bao-cao.pdf'},
          {'originalName': null},
        ],
      }));
      expect(m.attachmentNames, ['bao-cao.pdf', 'Tệp']);
      expect(m.preview, '📎 bao-cao.pdf');
    });

    test('system message without a sender', () {
      final m = ChatMessage.fromJson(_message({'senderId': null, 'senderDisplayName': null}));
      expect(m.senderId, isNull);
      expect(m.senderDisplayName, '');
    });
  });
}
