import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/call/call_controller.dart';
import 'package:messenger_mini/features/call/call_device.dart';
import 'package:messenger_mini/features/call/call_screens.dart';
import 'package:messenger_mini/features/call/calls_tab.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/shared/theme/theme.dart';

import 'harness.dart';

/// An INCOMING event from An (user 2) in conversation 10.
CallInfo incomingFromAn(FakeBackend fake, {bool video = false, int id = 88}) => CallInfo.fromJson({
      ...fake.callJson(id, caller: 2, callee: 1, video: video),
      'callId': id,
      'type': 'INCOMING',
      'actorId': 2,
    });

Iterable<String> _posts(FakeBackend b) =>
    b.requests.where((r) => r.method == 'POST').map((r) => r.url.path);

Future<TestApp> _pumpChat(WidgetTester tester, {ScreenConfig config = const ScreenConfig('411x891', Size(411, 891)), int id = 10}) {
  final fake = FakeBackend();
  return pumpScreen(tester, ChatPage(conversation: fake.conversation(id)), config: config, backend: fake);
}

void main() {
  group('Cuộc gọi đến', () {
    screenTest('thoại', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(), config: config);
      app.realtime.debugEmit(incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
      expect(find.text('Cuộc gọi thoại đến…'), findsOneWidget);
      expect(find.bySemanticsLabel('Nghe'), findsOneWidget);
      expect(find.bySemanticsLabel('Từ chối'), findsOneWidget);
      expect(app.ringer.ringing, isTrue);
    });

    screenTest('video', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(), config: config);
      app.realtime.debugEmit(incomingFromAn(app.backend, video: true));
      await pumpFrames(tester, frames: 3);
      expect(find.text('Cuộc gọi video đến…'), findsOneWidget);
    });

    testWidgets('answering: accept, then token, then the voice screen', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      app.realtime.debugEmit(incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      await tester.tap(find.bySemanticsLabel('Nghe'));
      await pumpFrames(tester);
      expect(_posts(app.backend), ['/api/v1/calls/88/accept', '/api/v1/calls/88/token']);
      expect(app.ringer.ringing, isFalse);
      expect(app.callMedia.log.first, 'join call-10-test video=false');
      expect(find.byType(VoiceCallScreen), findsOneWidget);
      expect(find.text('Đang kết nối…'), findsOneWidget);
    });

    testWidgets('declining tells the server and closes the screen', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      app.realtime.debugEmit(incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      await tester.tap(find.bySemanticsLabel('Từ chối'));
      await pumpFrames(tester);
      expect(_posts(app.backend), ['/api/v1/calls/88/reject']);
      expect(find.byType(IncomingCallScreen), findsNothing);
    });

    testWidgets('back does not dismiss a ringing call', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      app.realtime.debugEmit(incomingFromAn(app.backend));
      await pumpFrames(tester, frames: 3);
      await tester.binding.handlePopRoute();
      await pumpFrames(tester, frames: 2);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
    });

    testWidgets('a call still ringing after reconnecting shows up', (tester) async {
      final fake = FakeBackend();
      fake.ringingCalls = [fake.callJson(90, caller: 2, callee: 1)];
      await pumpScreen(tester, const HomePage(), backend: fake);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
    });
  });

  group('Gọi đi', () {
    screenTest('đang gọi thoại', (tester, config) async {
      final app = await _pumpChat(tester, config: config);
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      expect(find.byType(VoiceCallScreen), findsOneWidget);
      expect(find.text('Đang gọi…'), findsOneWidget);
      expect(find.bySemanticsLabel('Hủy'), findsOneWidget);
      final start = app.backend.requests.firstWhere((r) => r.method == 'POST' && r.url.path == '/api/v1/calls');
      expect(jsonDecode(start.body), {'conversationId': 10, 'calleeId': 2, 'callType': 'VOICE'});
    });

    testWidgets('hanging up while ringing cancels the call', (tester) async {
      final app = await _pumpChat(tester);
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      await tester.tap(find.bySemanticsLabel('Hủy'));
      await pumpFrames(tester);
      expect(_posts(app.backend), containsAllInOrder(['/api/v1/calls', '/api/v1/calls/77/token', '/api/v1/calls/77/cancel']));
      expect(find.byType(VoiceCallScreen), findsNothing);
      expect(app.callMedia.log.last, 'leave');
    });

    testWidgets('no microphone permission: explain and offer settings, no call', (tester) async {
      final app = await _pumpChat(tester);
      app.permissions.microphone = PermissionOutcome.permanentlyDenied;
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      expect(find.text('Cần quyền micro'), findsOneWidget);
      await tester.tap(find.text('Mở Cài đặt'));
      await pumpFrames(tester);
      expect(app.permissions.settingsOpened, 1);
      expect(_posts(app.backend), isEmpty);
    });

    testWidgets('mute and speaker toggle the media', (tester) async {
      final app = await _pumpChat(tester);
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      await tester.tap(find.bySemanticsLabel('Tắt mic'));
      await tester.tap(find.bySemanticsLabel('Loa'));
      await pumpFrames(tester);
      expect(app.callMedia.log, containsAll(['muted=true', 'speaker=true']));
      expect(find.bySemanticsLabel('Bật mic'), findsOneWidget);
    });

    screenTest('gọi video', (tester, config) async {
      final app = await _pumpChat(tester, config: config);
      await tester.tap(find.byTooltip('Gọi video'));
      await pumpFrames(tester);
      app.calls
        ..onRemoteJoined(2)
        ..onRemoteVideo(2, true);
      await pumpFrames(tester);
      expect(find.byType(VideoCallScreen), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Camera của bạn, kéo để đổi góc'),
          findsOneWidget);
      expect(find.bySemanticsLabel('Đổi camera'), findsOneWidget);
    });

    testWidgets('video: tapping the screen hides and shows the controls', (tester) async {
      final app = await _pumpChat(tester);
      await tester.tap(find.byTooltip('Gọi video'));
      await pumpFrames(tester);
      app.calls.onRemoteJoined(2);
      await pumpFrames(tester);
      double opacity() => tester.widget<AnimatedOpacity>(find.byKey(const ValueKey('call-controls'))).opacity;
      expect(opacity(), 1);
      await tester.tapAt(const Offset(200, 400));
      await pumpFrames(tester);
      expect(opacity(), 0);
      await tester.tapAt(const Offset(200, 400));
      await pumpFrames(tester);
      expect(opacity(), 1);
    });

    testWidgets('a voice call where the camera fails still works, with a notice', (tester) async {
      final app = await _pumpChat(tester);
      app.callMedia.cameraWorks = false;
      await tester.tap(find.byTooltip('Gọi video'));
      await pumpFrames(tester);
      expect(find.byType(VoiceCallScreen), findsOneWidget);
      expect(find.text('Không mở được camera, cuộc gọi tiếp tục chỉ có tiếng.'), findsOneWidget);
    });
  });

  group('Thu nhỏ', () {
    screenTest('thanh cuộc gọi phía trên', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(), config: config);
      await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
      app.calls.onRemoteJoined(2);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('Thu nhỏ'));
      await pumpFrames(tester);
      expect(find.byType(MiniCallBar), findsOneWidget);
      expect(find.textContaining('Đang trong cuộc gọi'), findsOneWidget);
      expect(find.text('Đoạn chat'), findsWidgets, reason: 'the app shows under the bar');
      await tester.tap(find.byType(MiniCallBar));
      await pumpFrames(tester);
      expect(find.byType(VoiceCallScreen), findsOneWidget);
    });

    testWidgets('Android back minimizes a full-screen call', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
      await pumpFrames(tester);
      await tester.binding.handlePopRoute();
      await pumpFrames(tester);
      expect(app.calls.active!.minimized, isTrue);
      expect(find.byType(MiniCallBar), findsOneWidget);
    });

    testWidgets('the call ending on the other side closes everything', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
      await pumpFrames(tester);
      app.realtime.debugEmit(CallInfo.fromJson({
        ...app.backend.callJson(77, caller: 1, callee: 2, status: 'REJECTED'),
        'callId': 77,
        'type': 'REJECTED',
      }));
      await pumpFrames(tester);
      expect(app.calls.active, isNull);
      expect(find.byType(VoiceCallScreen), findsNothing);
      expect(find.text('Người nhận đã từ chối cuộc gọi.'), findsOneWidget);
    });
  });

  group('Tab Cuộc gọi', () {
    screenTest('có dữ liệu', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
      expect(find.text('Cuộc gọi'), findsWidgets);
      // The fixtures are relative to now, so the day groups depend on the clock
      // (just after midnight "20 minutes ago" is yesterday).
      final groups = {
        for (final c in app.backend.callHistory) callDayGroup(CallInfo.fromJson(c).startedAt!).toUpperCase(),
      };
      for (final g in groups) {
        expect(find.text(g), findsOneWidget);
      }
      expect(groups.length, greaterThanOrEqualTo(2));
      expect(find.text('Thoại · Nhỡ'), findsOneWidget);
      expect(find.text('Video · 12 phút 34 giây'), findsOneWidget);
    });

    screenTest('rỗng', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 2), config: config, backend: FakeBackend(mode: FakeMode.empty));
      expect(find.text('Chưa có cuộc gọi nào'), findsOneWidget);
    });

    testWidgets('a missed call is red; call back rings the same person and type', (tester) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 2));
      final missedName = find.descendant(of: find.byType(CallsTab), matching: find.text('Nguyễn Văn An'));
      expect(tester.widget<Text>(missedName.first).style?.color, AppColors.light.danger);
      await tester.tap(find.byTooltip('Gọi video lại cho Lê Hoàng Cường'));
      await pumpFrames(tester);
      final start = app.backend.requests.firstWhere((r) => r.method == 'POST' && r.url.path == '/api/v1/calls');
      expect(jsonDecode(start.body), {'conversationId': 10, 'calleeId': 4, 'callType': 'VIDEO'});
    });

    test('history wording', () {
      final fake = FakeBackend();
      String detail(int i) => CallHistoryEntry(CallInfo.fromJson(fake.callHistory[i]), 1).detail;
      expect(detail(0), 'Thoại · Nhỡ');
      expect(detail(2), 'Thoại · Không trả lời');
      expect(detail(4), 'Thoại · Đã từ chối');
      expect(CallHistoryEntry(CallInfo.fromJson(fake.callHistory[0]), 1).missed, isTrue);
      expect(CallHistoryEntry(CallInfo.fromJson(fake.callHistory[2]), 1).missed, isFalse);
      expect(callDayGroup(DateTime(2026, 12, 1, 8), now: DateTime(2026, 12, 1, 20)), 'Hôm nay');
      expect(callDayGroup(DateTime(2026, 11, 30, 8), now: DateTime(2026, 12, 1, 20)), 'Hôm qua');
      expect(callDayGroup(DateTime(2026, 11, 2), now: DateTime(2026, 12, 1, 20)), 'Trước đó');
      expect(formatCallClock(const Duration(minutes: 2, seconds: 15)), '02:15');
      expect(formatCallClock(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    });
  });

  testWidgets('"Gọi lại" on a CALL card in a 1-to-1 chat starts a call', (tester) async {
    final app = await _pumpChat(tester, id: 14);
    await tester.tap(find.widgetWithText(TextButton, 'Gọi lại'));
    await pumpFrames(tester);
    final start = app.backend.requests.firstWhere((r) => r.method == 'POST' && r.url.path == '/api/v1/calls');
    expect(jsonDecode(start.body), {'conversationId': 14, 'calleeId': 7, 'callType': 'VOICE'});
    expect(app.calls.active?.phase, CallPhase.outgoing);
  });
}
