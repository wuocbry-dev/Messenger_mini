import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/app_lifecycle.dart';
import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/core/realtime.dart';
import 'package:messenger_mini/features/notification/local_notifier.dart';
import 'package:messenger_mini/features/notification/notification_center.dart';
import 'package:messenger_mini/features/notification/notification_settings.dart';

CallInfo _call({bool video = false, bool group = false, int caller = 2, int? actor}) => CallInfo.fromJson({
      'id': 5,
      'callId': 5,
      'conversationId': 10,
      'callerId': caller,
      'calleeId': group ? null : 1,
      'actorId': actor,
      'callType': video ? 'VIDEO' : 'VOICE',
      'status': 'RINGING',
      'groupCall': group,
      'participants': [
        {'userId': 2, 'username': 'an', 'displayName': 'Nguyễn Văn An', 'state': 'JOINED'},
        {'userId': 1, 'username': 'me', 'displayName': 'Trần Minh Anh', 'state': 'INVITED'},
        if (group) {'userId': 3, 'username': 'binh', 'displayName': 'Trần Thị Bình', 'state': 'JOINED'},
      ],
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppLifecycle', () {
    test('báo khi vào nền và khi quay lại; bỏ qua inactive', () async {
      final lifecycle = AppLifecycle();
      final changes = <bool>[];
      var resumed = 0;
      lifecycle.addListener(() => changes.add(lifecycle.foreground));
      final sub = lifecycle.resumed.listen((_) => resumed++);

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.inactive);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(changes, isEmpty, reason: 'a dialog or the shade is not leaving the app');

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.hidden);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(changes, [false, true]);
      expect(resumed, 1);
      await sub.cancel();
    });
  });

  group('RealtimeService.resume', () {
    test('không làm gì khi chưa đăng nhập hoặc đang kết nối', () {
      FlutterSecureStorage.setMockInitialValues({});
      final realtime = RealtimeService(ApiClient());
      expect(realtime.resume(), isFalse, reason: 'never asked to connect');
      realtime.connected.value = true;
      expect(realtime.resume(), isFalse);
    });
  });

  group('Payload thông báo', () {
    test('đọc lại được thông báo đã bấm', () {
      expect(parseNotificationTap(conversationPayload(12), null), const OpenConversationTap(12));
      expect(parseNotificationTap(callPayload(5), null), const CallTap(5));
      expect(parseNotificationTap(callPayload(5), kAnswerAction), const CallTap(5, answer: true));
      expect(parseNotificationTap(callPayload(5), kDeclineAction), const CallTap(5, answer: false));
      expect(parseNotificationTap('lạ', null), isNull);
      expect(parseNotificationTap(null, null), isNull);
    });

    test('id thông báo cuộc gọi không trùng id hội thoại', () {
      expect(callNotificationId(5), greaterThan(1000000));
      expect(callNotificationId(5), isNot(callNotificationId(6)));
    });
  });

  group('Nội dung thông báo cuộc gọi đến', () {
    test('1-1 thoại / video', () {
      expect(incomingCallText(_call(), 1, null), ('Nguyễn Văn An', 'Cuộc gọi thoại đến'));
      expect(incomingCallText(_call(video: true), 1, null), ('Nguyễn Văn An', 'Cuộc gọi video đến'));
    });

    test('nhóm: người mời mình và tên nhóm', () {
      final group = Conversation.fromJson({
        'id': 10,
        'type': 'GROUP',
        'title': 'Nhóm đồ án',
        'members': [],
      });
      expect(incomingCallText(_call(group: true, actor: 3), 1, group), ('Trần Thị Bình', 'Cuộc gọi nhóm thoại · Nhóm đồ án'));
      expect(incomingCallText(_call(group: true), 1, null), ('Nguyễn Văn An', 'Cuộc gọi nhóm thoại'));
    });
  });

  group('NotificationSettings', () {
    test('mặc định bật, lưu lựa chọn và lần đã hỏi quyền', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await NotificationSettings.load();
      expect(first.enabled, isTrue);
      expect(first.asked, isFalse);
      await first.setEnabled(false);
      await first.markAsked();

      final again = await NotificationSettings.load();
      expect(again.enabled, isFalse);
      expect(again.asked, isTrue);
    });
  });
}
