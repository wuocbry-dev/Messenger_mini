import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/chat/message_widgets.dart';
import 'package:messenger_mini/shared/errors.dart';
import 'package:messenger_mini/shared/format.dart';
import 'package:messenger_mini/shared/theme/theme.dart';

ChatMessage _m(int id, int? sender, DateTime at, {String type = 'TEXT'}) => ChatMessage(
      id: id,
      conversationId: 1,
      senderId: sender,
      senderDisplayName: 'x',
      type: type,
      content: 'hi',
      createdAt: at,
      receipts: {},
    );

void main() {
  group('friendlyError', () {
    test('maps known backend codes', () {
      expect(friendlyError(ApiException(409, 'Email already exists', code: 'EMAIL_ALREADY_EXISTS')),
          'Email này đã được đăng ký.');
    });

    test('falls back by status, never shows the raw English message', () {
      expect(friendlyError(ApiException(0, 'x')), kNetworkError);
      expect(friendlyError(ApiException(500, 'NullPointerException')), contains('Máy chủ'));
      expect(friendlyError(ApiException(418, 'teapot', code: 'WHAT')), kGenericError);
      expect(friendlyError(StateError('x')), kGenericError);
    });
  });

  group('format', () {
    final now = DateTime(2026, 12, 1, 15, 0); // a Tuesday

    test('day chip labels', () {
      expect(formatDayTime(DateTime(2026, 12, 1, 14, 2), now: now), 'Hôm nay 14:02');
      expect(formatDayTime(DateTime(2026, 11, 30, 9, 10), now: now), 'Hôm qua 09:10');
      expect(formatDayTime(DateTime(2026, 11, 27, 20, 15), now: now), 'Thứ 6 20:15');
      expect(formatDayTime(DateTime(2026, 10, 2, 8, 0), now: now), '02/10/2026 08:00');
    });

    test('list time', () {
      expect(formatListTime(DateTime(2026, 12, 1, 9, 5), now: now), '09:05');
      expect(formatListTime(DateTime(2026, 11, 29, 9, 5), now: now), 'CN');
      expect(formatListTime(DateTime(2026, 10, 12), now: now), '12/10');
    });

    test('last seen', () {
      expect(formatLastSeen(null), 'Không hoạt động');
      expect(formatLastSeen(now.subtract(const Duration(minutes: 5)), now: now), 'Hoạt động 5 phút trước');
    });

    test('short name and emoji-only', () {
      expect(shortName('Nguyễn Văn An'), 'An');
      expect(isEmojiOnly('👍'), isTrue);
      expect(isEmojiOnly('😄 😄'), isTrue);
      expect(isEmojiOnly('❤️'), isTrue);
      expect(isEmojiOnly('👨‍👩‍👧'), isTrue);
      expect(isEmojiOnly('🇻🇳'), isTrue);
      expect(isEmojiOnly('👍👍👍👍'), isFalse);
      expect(isEmojiOnly('ok 👍'), isFalse);
      expect(isEmojiOnly('123'), isFalse);
      expect(isEmojiOnly(''), isFalse);
      expect(isEmojiOnly(null), isFalse);
    });
  });

  group('MessageLayout', () {
    final t = DateTime(2026, 12, 1, 10);

    test('consecutive messages from one sender within 2 minutes form a run', () {
      final a = _m(1, 2, t);
      final b = _m(2, 2, t.add(const Duration(seconds: 50)));
      final c = _m(3, 2, t.add(const Duration(minutes: 1, seconds: 40)));
      expect(MessageLayout.of(a, newer: b), isA<MessageLayout>().having((l) => l.lastInGroup, 'last', false));
      final mid = MessageLayout.of(b, older: a, newer: c);
      expect(mid.firstInGroup, isFalse);
      expect(mid.lastInGroup, isFalse);
      expect(MessageLayout.of(c, older: b).lastInGroup, isTrue);
    });

    test('another sender or a 2 minute gap breaks the run', () {
      final a = _m(1, 2, t);
      expect(MessageLayout.of(_m(2, 3, t.add(const Duration(seconds: 5))), older: a).firstInGroup, isTrue);
      expect(MessageLayout.of(_m(3, 2, t.add(const Duration(minutes: 2))), older: a).firstInGroup, isTrue);
    });

    test('day chip on the first message, a new day, or a 30 minute gap', () {
      final a = _m(1, 2, t);
      expect(MessageLayout.of(a).showDayChip, isTrue);
      expect(MessageLayout.of(_m(2, 2, t.add(const Duration(minutes: 29))), older: a).showDayChip, isFalse);
      expect(MessageLayout.of(_m(3, 2, t.add(const Duration(minutes: 30))), older: a).showDayChip, isTrue);
      expect(MessageLayout.of(_m(4, 2, DateTime(2026, 12, 2, 0, 1)), older: _m(5, 2, DateTime(2026, 12, 1, 23, 59)))
          .showDayChip, isTrue);
    });

    test('system messages never join a run', () {
      final a = _m(1, null, t, type: 'SYSTEM');
      expect(MessageLayout.of(_m(2, null, t.add(const Duration(seconds: 1)), type: 'SYSTEM'), older: a).firstInGroup,
          isTrue);
    });
  });

  group('ThemeController', () {
    test('saves and restores the choice', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await ThemeController.load();
      expect(first.mode, ThemeMode.system);
      await first.setMode(ThemeMode.dark);
      final second = await ThemeController.load();
      expect(second.mode, ThemeMode.dark);
      expect(ThemeController.label(ThemeMode.system), 'Theo hệ thống');
    });
  });
}
