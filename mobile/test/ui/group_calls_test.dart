import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/call/call_screens.dart';
import 'package:messenger_mini/features/call/group_call.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/chat/people_picker_page.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/shared/ui/ui.dart';

import 'harness.dart';

/// A realtime event about group call [id] in the group chat (11).
CallInfo groupEvent(FakeBackend fake, String type, Map<int, String> people,
        {int id = 78, int caller = 1, int? actor, bool video = false, int conversation = 11, String status = 'ACCEPTED'}) =>
    CallInfo.fromJson({
      ...fake.groupCallJson(id, conversation: conversation, caller: caller, people: people, video: video, status: status),
      'groupCall': null,
      'callId': id,
      'type': type,
      'actorId': actor ?? caller,
    });

/// [f] on the call screen (the app underneath shows the same names).
Finder _onCall(Finder f) => find.descendant(of: find.byType(GroupCallScreen), matching: f);

Iterable<String> _posts(FakeBackend b) => b.requests.where((r) => r.method == 'POST').map((r) => r.url.path);

/// Me in a group call with [people] people; the last one is still being rung.
Future<TestApp> pumpGroupCall(WidgetTester tester, ScreenConfig config, int people) async {
  final app = await pumpScreen(tester, const HomePage(), config: config);
  final start = app.calls.startCall(conversationId: 11, video: false, title: 'Nhóm đồ án Mobile');
  await pumpFrames(tester, frames: 3);
  await start;
  emitEvent(
    app,
    groupEvent(app.backend, 'PARTICIPANT_JOINED', {
      for (var id = 1; id <= people; id++) id: id == people && people > 2 ? 'INVITED' : 'JOINED',
    }, actor: 2),
  );
  await pumpFrames(tester, frames: 3);
  return app;
}

void main() {
  group('Lưới gọi nhóm', () {
    for (final n in [2, 3, 5, 8]) {
      screenTest('$n người', (tester, config) async {
        final app = await pumpGroupCall(tester, config, n);
        // A few people talking and one muted, so every tile state shows.
        app.calls.onSpeaking({2});
        app.calls.onRemoteMuted(3, true);
        await pumpFrames(tester, frames: 3);

        expect(find.byType(GroupCallScreen), findsOneWidget);
        expect(_onCall(find.text('Nhóm đồ án Mobile')), findsOneWidget);
        final tiles = find.byType(CallTile);
        expect(tiles, findsNWidgets(n));
        // Equal tiles, in the shape the guide asks for.
        final sizes = {for (final e in tiles.evaluate()) tester.getSize(find.byWidget(e.widget))};
        expect(sizes.length, 1, reason: 'every tile has the same size');
        final shape = callGridShape(n);
        final rows = {for (final e in tiles.evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dy.round()};
        expect(rows.length, shape.rows);
        if (n > 2) expect(_onCall(find.textContaining('Đang gọi…')), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('đang nói')), findsOneWidget);
      });
    }

    testWidgets('a voice call that becomes video: everyone keeps their camera off until they turn it on', (tester) async {
      final app = await pumpGroupCall(tester, const ScreenConfig('411x891', Size(411, 891)), 3);
      emitEvent(app, groupEvent(app.backend, 'MEDIA_UPGRADED', {1: 'JOINED', 2: 'JOINED', 3: 'JOINED'}, video: true, actor: 2));
      await pumpFrames(tester, frames: 3);
      expect(app.calls.active!.video, isTrue);
      expect(app.calls.active!.cameraOn, isFalse);
      expect(find.byType(GroupCallScreen), findsOneWidget, reason: 'a group stays on the grid');
    });

    testWidgets('ENDED closes the grid', (tester) async {
      final app = await pumpGroupCall(tester, const ScreenConfig('411x891', Size(411, 891)), 3);
      emitEvent(app, groupEvent(app.backend, 'ENDED', {1: 'JOINED', 2: 'LEFT', 3: 'MISSED'}, status: 'ENDED', actor: 2));
      await pumpFrames(tester);
      expect(find.byType(GroupCallScreen), findsNothing);
      expect(app.callMedia.log.last, 'leave');
    });

    testWidgets('minimized: the bar names the group call', (tester) async {
      final app = await pumpGroupCall(tester, const ScreenConfig('411x891', Size(411, 891)), 3);
      app.calls.minimize();
      await pumpFrames(tester, frames: 3);
      expect(find.descendant(of: find.byType(MiniCallBar), matching: find.text('Nhóm đồ án Mobile')), findsOneWidget);
    });
  });

  group('Người tham gia', () {
    screenTest('bottom sheet', (tester, config) async {
      final app = await pumpGroupCall(tester, config, 5);
      emitEvent(app, groupEvent(app.backend, 'PARTICIPANT_DECLINED', {1: 'JOINED', 2: 'JOINED', 3: 'JOINED', 4: 'DECLINED', 5: 'INVITED', 6: 'LEFT'}, actor: 4));
      await pumpFrames(tester, frames: 3);
      await tester.tap(find.byTooltip('Người tham gia'));
      await pumpFrames(tester);
      expect(find.byType(CallParticipantsSheet), findsOneWidget);
      expect(find.text('Người tham gia (3)'), findsOneWidget);
      expect(find.text('Đã từ chối'), findsOneWidget);
      expect(find.text('Đã rời cuộc gọi'), findsOneWidget);
      expect(find.textContaining('(Bạn)'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Thêm người'), findsOneWidget);
    });

    testWidgets('Thêm người → picker → POST /invite', (tester) async {
      final app = await pumpGroupCall(tester, const ScreenConfig('411x891', Size(411, 891)), 3);
      await tester.tap(find.bySemanticsLabel('Thêm người'));
      await pumpFrames(tester);
      expect(find.byType(PeoplePickerPage), findsOneWidget);
      expect(find.text('Thêm vào cuộc gọi'), findsOneWidget);
      expect(find.text('Đang trong cuộc gọi'), findsWidgets, reason: 'people in the call are locked');
      await tester.tap(find.text('Võ Minh Em'));
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('Gọi thêm (1)'));
      await pumpFrames(tester, frames: 16);
      final invite = app.backend.requests.lastWhere((r) => r.url.path == '/api/v1/calls/78/invite');
      expect(jsonDecode(invite.body), {'userIds': [6]});
      expect(find.byType(PeoplePickerPage), findsNothing);
      expect(app.calls.active!.info.participant(6)?.state, 'INVITED');
    });

    screenTest('màn chọn người cho cuộc gọi 1-1 (tạo nhóm)', (tester, config) async {
      final app = await pumpScreen(tester, ChatPage(conversation: FakeBackend().conversation(10)), config: config);
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      emitEvent(app, CallInfo.fromJson({
        ...app.backend.callJson(77, caller: 1, callee: 2, status: 'ACCEPTED', calleeState: 'JOINED'),
        'callId': 77,
        'type': 'ACCEPTED',
        'actorId': 2,
      }));
      await pumpFrames(tester, frames: 3);
      await tester.tap(find.bySemanticsLabel('Thêm người'));
      await pumpFrames(tester);
      expect(find.text('Thêm người sẽ tạo một nhóm chat mới với mọi người trong cuộc gọi.'), findsOneWidget);
      expect(find.text('THÊM TỐI ĐA 6 NGƯỜI'), findsOneWidget);
    });
  });

  group('Bắt đầu và tham gia', () {
    testWidgets('call buttons in a group chat ring the whole group', (tester) async {
      final fake = FakeBackend();
      final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), backend: fake);
      await tester.tap(find.byTooltip('Gọi video'));
      await pumpFrames(tester);
      final start = app.backend.requests.firstWhere((r) => r.method == 'POST' && r.url.path == '/api/v1/calls');
      expect(jsonDecode(start.body), {'conversationId': 11, 'calleeId': null, 'callType': 'VIDEO'});
      expect(find.byType(GroupCallScreen), findsOneWidget);
      expect(find.byType(CallTile), findsNWidgets(4));
    });

    screenTest('dải "Tham gia" trong chat', (tester, config) async {
      final fake = FakeBackend();
      fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED', 1: 'LEFT'})];
      final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
      expect(find.byType(JoinCallBanner), findsOneWidget);
      expect(find.text('Đang có cuộc gọi · 2 người'), findsOneWidget);
      await tester.tap(find.text('Tham gia'));
      await pumpFrames(tester);
      expect(_posts(app.backend), containsAllInOrder(['/api/v1/calls/95/join', '/api/v1/calls/95/token']));
      expect(find.byType(GroupCallScreen), findsOneWidget);
      expect(_onCall(find.text('Nhóm đồ án Mobile')), findsOneWidget);
      expect(find.text('Đang có cuộc gọi · 2 người'), findsNothing, reason: 'no banner for the call I am in');
    });

    testWidgets('the call buttons join the running call instead of starting another', (tester) async {
      final fake = FakeBackend();
      fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED'})];
      final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), backend: fake);
      await tester.tap(find.byTooltip('Gọi thoại'));
      await pumpFrames(tester);
      expect(_posts(app.backend), isNot(contains('/api/v1/calls')));
      expect(_posts(app.backend), contains('/api/v1/calls/95/join'));
    });

    screenTest('chip "Đang gọi" trong danh sách', (tester, config) async {
      final fake = FakeBackend();
      fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED'})];
      await pumpScreen(tester, const HomePage(), config: config, backend: fake);
      expect(find.byType(InCallChip), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Nhóm đồ án Mobile.*đang có cuộc gọi')), findsOneWidget);
    });

    testWidgets('a CALL message refreshes what I can join', (tester) async {
      final fake = FakeBackend();
      fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED'})];
      final app = await pumpScreen(tester, const HomePage(), backend: fake);
      expect(find.byType(InCallChip), findsOneWidget);
      fake.joinableCalls = [];
      emitEvent(app, ChatMessage.fromJson({
        'id': 999,
        'conversationId': 11,
        'senderId': 3,
        'type': 'CALL',
        'content': null,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'call': {'callId': 95, 'callType': 'VOICE', 'status': 'ENDED', 'callerId': 3, 'groupCall': true, 'joinedCount': 2, 'durationSeconds': 60},
      }));
      await pumpFrames(tester);
      expect(find.byType(InCallChip), findsNothing);
    });

    screenTest('cuộc gọi nhóm đến', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(), config: config);
      emitEvent(app, groupEvent(app.backend, 'INCOMING', {3: 'JOINED', 4: 'JOINED', 1: 'INVITED', 5: 'INVITED'}, id: 96, caller: 3, actor: 4));
      await pumpFrames(tester, frames: 3);
      expect(find.byType(IncomingCallScreen), findsOneWidget);
      expect(find.descendant(of: find.byType(IncomingCallScreen), matching: find.text('Lê Hoàng Cường')), findsOneWidget, reason: 'the person who added me');
      expect(find.text('Cuộc gọi nhóm thoại · 4 người'), findsOneWidget);
    });

    testWidgets('CONVERSATION_CHANGED fetches the new group chat', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      emitEvent(app, groupEvent(app.backend, 'CONVERSATION_CHANGED', {1: 'JOINED', 2: 'JOINED', 3: 'INVITED'}, id: 77, conversation: 11, actor: 2));
      await pumpFrames(tester);
      expect(app.backend.requests.where((r) => r.method == 'GET' && r.url.path == '/api/v1/conversations/11'), isNotEmpty);
    });
  });
}
