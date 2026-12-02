import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/call/call_screens.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/features/home/session_scope.dart';
import 'package:messenger_mini/features/notification/local_notifier.dart';

import 'calls_test.dart' show incomingFromAn;
import 'harness.dart';

ChatMessage _text(int id, int conversationId, int senderId, String sender, String content) => ChatMessage.fromJson({
      'id': id,
      'conversationId': conversationId,
      'senderId': senderId,
      'senderDisplayName': sender,
      'type': 'TEXT',
      'content': content,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });

Future<TestApp> _pumpHome(WidgetTester tester, {ScreenConfig config = const ScreenConfig('411x891', Size(411, 891))}) =>
    pumpScreen(tester, const SessionScope(child: HomePage()), config: config);

/// Sends the app to the background (or back) the way the OS would.
Future<void> _background(WidgetTester tester, TestApp app, bool background) async {
  app.lifecycle.didChangeAppLifecycleState(background ? AppLifecycleState.paused : AppLifecycleState.resumed);
  await pumpFrames(tester, frames: 3);
}

Iterable<String> _paths(FakeBackend b, String method) =>
    b.requests.where((r) => r.method == method).map((r) => r.url.path);

void main() {
  group('Thông báo tin nhắn', () {
    testWidgets('ở nền: tên hội thoại + preview, mỗi hội thoại một thông báo', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, _text(500, 10, 2, 'Nguyễn Văn An', 'Tối nay họp nhé'));
      emitEvent(app, _text(501, 11, 3, 'Trần Thị Bình', 'Mình gửi file rồi'));
      emitEvent(app, _text(502, 10, 2, 'Nguyễn Văn An', 'Nhớ mang máy'));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.messages[10], ('Nguyễn Văn An', 'Nhớ mang máy'));
      expect(app.notifier.messages[11], ('Nhóm đồ án Mobile', 'Trần Thị Bình: Mình gửi file rồi'));
      expect(app.notifier.messages, hasLength(2));
    });

    testWidgets('không báo khi app đang mở, tin của mình, hoặc đã tắt thông báo', (tester) async {
      final app = await _pumpHome(tester);
      emitEvent(app, _text(500, 10, 2, 'Nguyễn Văn An', 'Đang mở app'));
      await pumpFrames(tester, frames: 3);
      await _background(tester, app, true);
      emitEvent(app, _text(501, 10, 1, 'Trần Minh Anh', 'Tin của mình'));
      await app.notifications.setEnabled(false);
      emitEvent(app, _text(502, 10, 2, 'Nguyễn Văn An', 'Đã tắt'));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.posted, isEmpty);
    });

    testWidgets('quay lại app thì xóa thông báo tin nhắn', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, _text(500, 10, 2, 'Nguyễn Văn An', 'Chào'));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.messages, isNotEmpty);
      await _background(tester, app, false);
      expect(app.notifier.messages, isEmpty);
    });

    testWidgets('bấm thông báo mở đúng cuộc chat', (tester) async {
      final app = await _pumpHome(tester);
      app.notifier.tap(const OpenConversationTap(11));
      await pumpFrames(tester);
      expect(find.byType(ChatPage), findsOneWidget);
      expect(find.text('Nhóm đồ án Mobile'), findsWidgets);
      expect(app.store!.activeConversationId, 11);
    });
  });

  group('Thông báo cuộc gọi đến', () {
    testWidgets('ở nền có thông báo, hết đổ chuông thì gỡ', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.calls[88], ('Nguyễn Văn An', 'Cuộc gọi thoại đến'));
      emitEvent(app, CallInfo.fromJson({
        ...app.backend.callJson(88, caller: 2, callee: 1, status: 'CANCELLED'),
        'callId': 88,
        'type': 'CANCELLED',
      }));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.calls, isEmpty);
    });

    testWidgets('mở app thì màn cuộc gọi đến thay cho thông báo', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, incomingFromAn(app.backend, video: true));
      await pumpFrames(tester, frames: 3);
      expect(app.notifier.calls[88], ('Nguyễn Văn An', 'Cuộc gọi video đến'));
      await _background(tester, app, false);
      expect(app.notifier.calls, isEmpty);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
    });

    testWidgets('nút Nghe trên thông báo nhận cuộc gọi', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      await _background(tester, app, false);
      app.notifier.tap(const CallTap(88, answer: true));
      await pumpFrames(tester);
      expect(_paths(app.backend, 'POST'), containsAllInOrder(['/api/v1/calls/88/accept', '/api/v1/calls/88/token']));
      expect(find.byType(VoiceCallScreen), findsOneWidget);
    });

    testWidgets('nút Nghe trước khi cuộc gọi kịp hiện lại sau khi mở app', (tester) async {
      final app = await _pumpHome(tester);
      app.notifier.tap(const CallTap(88, answer: true));
      await pumpFrames(tester, frames: 3);
      expect(_paths(app.backend, 'POST'), isEmpty);
      // The call comes back with the catch-up after resuming.
      emitEvent(app, incomingFromAn(app.backend));
      await pumpFrames(tester);
      expect(_paths(app.backend, 'POST'), contains('/api/v1/calls/88/accept'));
    });

    testWidgets('nút Từ chối trên thông báo', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      emitEvent(app, incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      app.notifier.tap(const CallTap(88, answer: false));
      await pumpFrames(tester);
      expect(_paths(app.backend, 'POST'), ['/api/v1/calls/88/reject']);
      expect(app.calls.incoming, isNull);
      expect(app.notifier.calls, isEmpty);
    });
  });

  group('Quay lại app', () {
    testWidgets('tải lại hội thoại và hỏi cuộc gọi đang có', (tester) async {
      final app = await _pumpHome(tester);
      await _background(tester, app, true);
      app.backend.requests.clear();
      app.backend.ringingCalls = [app.backend.callJson(88, caller: 2, callee: 1)];
      await _background(tester, app, false);
      await pumpFrames(tester);
      final gets = _paths(app.backend, 'GET').toList();
      expect(gets, contains('/api/v1/conversations'));
      expect(gets, contains('/api/v1/calls/active'));
      expect(find.byType(IncomingCallScreen), findsOneWidget);
    });

    testWidgets('hỏi quyền thông báo một lần sau khi đăng nhập; từ chối thì tắt công tắc', (tester) async {
      final app = await pumpScreen(
        tester,
        const SessionScope(child: HomePage()),
        notificationsAsked: false,
        notificationPermission: false,
      );
      expect(app.notifier.permissionRequests, 1);
      expect(app.notifications.enabled, isFalse);
      expect(app.notifications.asked, isTrue);
    });

    testWidgets('đã hỏi rồi thì không hỏi lại', (tester) async {
      final app = await _pumpHome(tester);
      expect(app.notifier.permissionRequests, 0);
      expect(app.notifications.enabled, isTrue);
    });
  });

  group('Cài đặt › Thông báo', () {
    screenTest('công tắc bật/tắt', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
      expect(find.text('Thông báo'), findsOneWidget);
      await tester.tap(find.text('Thông báo'));
      await pumpFrames(tester);
      expect(app.notifications.enabled, isFalse);
      await tester.tap(find.text('Thông báo'));
      await pumpFrames(tester);
      expect(app.notifications.enabled, isTrue);
      expect(app.notifier.permissionRequests, 1);
    });

    testWidgets('bị từ chối quyền thì vẫn tắt và có hướng dẫn', (tester) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 3));
      await app.notifications.setEnabled(false);
      app.notifier.permission = false;
      await pumpFrames(tester);
      await tester.tap(find.text('Thông báo'));
      await pumpFrames(tester);
      expect(app.notifications.enabled, isFalse);
      expect(find.textContaining('cho phép Messenger Mini gửi thông báo'), findsOneWidget);
    });
  });
}
