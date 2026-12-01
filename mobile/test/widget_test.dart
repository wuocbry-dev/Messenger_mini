import 'package:flutter_test/flutter_test.dart';

import 'package:messenger_mini/core/config.dart';
import 'package:messenger_mini/core/models.dart';

void main() {
  test('WebSocket URL is derived from the API URL', () {
    expect(AppConfig.wsUrl, 'ws://10.0.2.2:8080/ws');
  });

  test('direct conversation is titled after the other member', () {
    final conv = Conversation.fromJson({
      'id': 1,
      'type': 'DIRECT',
      'members': [
        {'userId': 1, 'username': 'me', 'displayName': 'Me'},
        {'userId': 2, 'username': 'an', 'displayName': 'An Nguyen'},
      ],
    });
    expect(conv.displayTitle(1), 'An Nguyen');
    expect(conv.otherMember(1)?.userId, 2);
  });

  test('server timestamps without an offset are read as UTC', () {
    expect(parseDate('2026-12-01T12:05:41.518')!.toUtc(), DateTime.utc(2026, 12, 1, 12, 5, 41, 518));
    expect(parseDate('2026-12-01T12:05:41Z')!.toUtc(), DateTime.utc(2026, 12, 1, 12, 5, 41));
    expect(parseDate(null), isNull);
  });

  test('receipt updates mark a message as read', () {
    final msg = ChatMessage.fromJson({
      'id': 10,
      'conversationId': 1,
      'senderId': 1,
      'senderDisplayName': 'Me',
      'type': 'TEXT',
      'content': 'hi',
      'createdAt': '2026-12-01T10:00:00',
      'receipts': [
        {'userId': 2, 'deliveredAt': '2026-12-01T10:00:01', 'readAt': null},
      ],
    });
    expect(msg.readBy(2), isFalse);
    msg.applyReceipt(ReceiptEvent(
      messageId: 10,
      conversationId: 1,
      userId: 2,
      state: 'READ',
      readAt: DateTime(2026, 12, 1, 10, 1),
    ));
    expect(msg.readBy(2), isTrue);
  });
}
