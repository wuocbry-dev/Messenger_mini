import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/chat/attachment_widgets.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/chat/chat_store.dart';
import 'package:messenger_mini/features/chat/conversation_info_page.dart';
import 'package:messenger_mini/features/chat/message_cards.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/shared/ui/ui.dart';

import 'harness.dart';

Finder _button(String label) => find.widgetWithText(FilledButton, label);
bool _enabled(WidgetTester tester, Finder f) => tester.widget<FilledButton>(f).onPressed != null;

/// The new-group picker, opened the way users reach it: ✎ → "Tạo nhóm mới".
Future<TestApp> _openNewGroup(WidgetTester tester, {ScreenConfig config = const ScreenConfig('411x891', Size(411, 891))}) async {
  final app = await pumpScreen(tester, const HomePage(), config: config);
  await tester.tap(find.byTooltip('Soạn tin'));
  await pumpFrames(tester);
  await tester.tap(find.text('Tạo nhóm mới'));
  await pumpFrames(tester);
  return app;
}

/// The message list (the composer has its own Scrollable).
Finder _messageList() =>
    find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

Future<void> _tapPerson(WidgetTester tester, String name) async {
  final row = find.widgetWithText(UserTile, name);
  await tester.ensureVisible(row);
  await tester.tap(row);
  await tester.pump();
}

void main() {
  group('Tạo nhóm', () {
    screenTest('màn chọn người', (tester, config) async {
      await _openNewGroup(tester, config: config);
      expect(find.text('Nhóm mới'), findsOneWidget);
      expect(find.text('CHỌN ÍT NHẤT 2 NGƯỜI'), findsOneWidget);
      expect(find.byType(UserTile), findsWidgets);
      expect(_enabled(tester, _button('Tạo nhóm')), isFalse);
    });

    screenTest('đã chọn 2 người', (tester, config) async {
      await _openNewGroup(tester, config: config);
      await _tapPerson(tester, 'Nguyễn Văn An');
      await _tapPerson(tester, 'Trần Thị Bình');
      expect(find.byType(InputChip), findsNWidgets(2));
      expect(_enabled(tester, _button('Tạo nhóm (2)')), isTrue);
    });

    testWidgets('one person is not enough; tapping again unselects', (tester) async {
      await _openNewGroup(tester);
      await _tapPerson(tester, 'Nguyễn Văn An');
      expect(_enabled(tester, _button('Tạo nhóm (1)')), isFalse);
      await _tapPerson(tester, 'Nguyễn Văn An');
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('creates the group and opens its chat', (tester) async {
      final app = await _openNewGroup(tester);
      await tester.enterText(find.byType(TextFormField), 'Đi chơi cuối tuần');
      await _tapPerson(tester, 'Nguyễn Văn An');
      await _tapPerson(tester, 'Phạm Thu Dung');
      await tester.tap(_button('Tạo nhóm (2)'));
      await pumpFrames(tester);

      final create = app.backend.requests.lastWhere((r) => r.url.path == '/api/v1/conversations/group');
      expect(jsonDecode(create.body), {'title': 'Đi chơi cuối tuần', 'memberIds': [2, 5]});
      expect(find.byType(ChatPage), findsOneWidget);
      expect(find.text('Đi chơi cuối tuần'), findsWidgets);
      expect(app.store!.conversationById(20), isNotNull);
    });

    testWidgets('search also asks the server and never offers me', (tester) async {
      final app = await _openNewGroup(tester);
      await tester.enterText(find.byType(TextField).last, 'minh');
      await tester.pump(const Duration(milliseconds: 350));
      await pumpFrames(tester);
      expect(app.backend.requests.any((r) => r.url.path == '/api/v1/users/search'), isTrue);
      expect(find.widgetWithText(UserTile, 'Võ Minh Em'), findsOneWidget);
      expect(find.widgetWithText(UserTile, 'Trần Minh Anh'), findsNothing);
    });
  });

  group('Thông tin hội thoại', () {
    Future<TestApp> pumpInfo(WidgetTester tester, ScreenConfig config, int id) async {
      final fake = FakeBackend();
      final app = await pumpScreen(tester, const SizedBox(), config: config, backend: fake);
      // Push the page above the store, like the chat screen does.
      final ctx = tester.element(find.byType(SizedBox).first);
      final store = app.store ?? Provider.of<ChatStore>(ctx, listen: false);
      Navigator.of(ctx).push(MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(value: store, child: ConversationInfoPage(conversation: fake.conversation(id))),
      ));
      await pumpFrames(tester);
      return app;
    }

    screenTest('1-1', (tester, config) async {
      await pumpInfo(tester, config, 10);
      expect(find.text('Nguyễn Văn An'), findsOneWidget);
      expect(find.text('Đang hoạt động'), findsOneWidget);
      expect(find.text('Trang cá nhân'), findsOneWidget);
      expect(find.text('Thêm người'), findsNothing, reason: 'direct chats cannot grow');
      expect(find.textContaining('THÀNH VIÊN'), findsNothing);
    });

    screenTest('nhóm', (tester, config) async {
      await pumpInfo(tester, config, 11);
      expect(find.text('Nhóm đồ án Mobile'), findsOneWidget);
      expect(find.text('4 thành viên'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('THÀNH VIÊN (4)'), 100, scrollable: find.byType(Scrollable).last);
      expect(find.text('Trần Minh Anh (Bạn)'), findsOneWidget);
    });

    testWidgets('direct chats can call from the info page; groups wait for P6', (tester) async {
      await pumpInfo(tester, screenConfigs[1], 10);
      expect(find.bySemanticsLabel('Gọi thoại'), findsOneWidget);
      expect(find.bySemanticsLabel('Gọi video'), findsOneWidget);
    });

    testWidgets('adding people: members are locked, the new one is sent', (tester) async {
      final app = await pumpInfo(tester, screenConfigs[1], 11);
      await tester.tap(find.text('Thêm người').first);
      await pumpFrames(tester);
      expect(find.text('Thêm người'), findsWidgets);
      expect(find.text('Đã ở trong nhóm'), findsNWidgets(3));
      expect(_enabled(tester, _button('Thêm')), isFalse);
      await _tapPerson(tester, 'Nguyễn Văn An');
      await tester.tap(_button('Thêm (1)'));
      await pumpFrames(tester);
      final add = app.backend.requests.lastWhere((r) => r.url.path.endsWith('/members'));
      expect(jsonDecode(add.body), {'userIds': [2]});
      expect(find.text('5 thành viên'), findsOneWidget);
      expect(find.text('Đã thêm người vào nhóm.'), findsOneWidget);
    });
  });

  group('Chat nhóm đủ loại tin', () {
    Future<TestApp> pumpGroup(WidgetTester tester, ScreenConfig config) {
      final fake = FakeBackend();
      return pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
    }

    screenTest('text, file, ảnh, CALL, SYSTEM', (tester, config) async {
      await pumpGroup(tester, config);
      final list = _messageList();
      for (final f in [
        find.byType(FileCard),
        find.byType(AttachmentImage),
        find.text('Cuộc gọi nhóm thoại bị nhỡ'),
        find.text('Cuộc gọi nhóm video'),
        find.textContaining('đã tạo nhóm'),
      ]) {
        await tester.scrollUntilVisible(f, 200, scrollable: list);
        expect(f, findsWidgets);
      }
    });

    testWidgets('call cards: missed is red for me, mine shows duration; Gọi lại rings the group', (tester) async {
      final app = await pumpGroup(tester, screenConfigs[1]);
      final list = _messageList();
      final missed = find.text('Cuộc gọi nhóm thoại bị nhỡ');
      await tester.scrollUntilVisible(missed, 200, scrollable: list);
      expect(tester.widget<Text>(missed).style?.color, AppColors.dark.danger);
      await tester.scrollUntilVisible(find.text('12 phút 34 giây · 3 người'), 200, scrollable: list);
      final callBack = find.widgetWithText(TextButton, 'Gọi lại');
      expect(callBack, findsWidgets);
      await tester.tap(callBack.first);
      await pumpFrames(tester);
      final start = app.backend.requests.lastWhere((r) => r.url.path == '/api/v1/calls');
      expect(start.body, contains('"calleeId":null'), reason: 'a group call rings every member');
      expect(app.calls.active?.group, isTrue);
      await app.calls.hangUp();
      await pumpFrames(tester);
    });

    testWidgets('several people typing: header names them', (tester) async {
      final app = await pumpGroup(tester, screenConfigs[1]);
      emitTyping(app, 11, 3);
      emitTyping(app, 11, 4);
      emitTyping(app, 11, 5);
      await pumpFrames(tester, frames: 2);
      expect(find.text('Bình và 2 người khác đang soạn tin…'), findsOneWidget);
    });

    testWidgets('header opens the conversation info', (tester) async {
      await pumpGroup(tester, screenConfigs[1]);
      await tester.tap(find.byTooltip('Thông tin cuộc trò chuyện'));
      await pumpFrames(tester);
      expect(find.byType(ConversationInfoPage), findsOneWidget);
    });
  });

  group('Danh sách hội thoại', () {
    testWidgets('call previews are worded for me', (tester) async {
      await pumpScreen(tester, const HomePage());
      expect(find.text('Cuộc gọi thoại bị nhỡ'), findsOneWidget);
    });

    testWidgets('group typing says who', (tester) async {
      final app = await pumpScreen(tester, const HomePage());
      emitTyping(app, 11, 3);
      await pumpFrames(tester, frames: 2);
      expect(find.text('Bình đang soạn tin…'), findsOneWidget);
    });
  });

  group('Phân trang', () {
    testWidgets('scrolling up loads older pages without duplicates', (tester) async {
      final fake = FakeBackend(longHistory: 70);
      final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(15)), backend: fake);
      List<int> pagesAsked() => fake.requests
          // The chat list also asks for page 0 with size 1 (last message).
          .where((r) => r.url.path == '/api/v1/conversations/15/messages' && r.url.queryParameters['size'] == '30')
          .map((r) => int.parse(r.url.queryParameters['page']!))
          .toList();
      expect(pagesAsked(), [0]);

      // A live message arrives first: page 1 now overlaps page 0 by one row.
      app.realtime.debugEmit(ChatMessage.fromJson({
        'id': 2000,
        'conversationId': 15,
        'senderId': 2,
        'senderDisplayName': 'Nguyễn Văn An',
        'type': 'TEXT',
        'content': 'Tin mới',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      }));
      await pumpFrames(tester, frames: 2);

      final list = _messageList();
      await tester.scrollUntilVisible(find.text('Tin số 1'), 600, scrollable: list, maxScrolls: 200);
      await pumpFrames(tester);
      expect(pagesAsked(), [0, 1, 2]);
      expect(find.text('Tin số 1'), findsOneWidget);
      // Back down towards the newest: rows around the page seam and the live
      // message each show exactly once.
      for (final text in ['Tin số 40', 'Tin số 41', 'Tin mới']) {
        await tester.scrollUntilVisible(find.text(text), -300, scrollable: _messageList(), maxScrolls: 200);
        expect(find.text(text), findsOneWidget, reason: '$text shows exactly once');
      }
      final state = tester.state(find.byType(ChatPage));
      // 70 history rows + 1 live message, no duplicates.
      expect((state as dynamic).debugMessageCount, 71);
    });
  });
}
