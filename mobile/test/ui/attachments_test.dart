import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/chat/attachment_picker.dart';
import 'package:messenger_mini/features/chat/attachment_widgets.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/chat/chat_store.dart';
import 'package:messenger_mini/features/chat/conversation_info_page.dart';
import 'package:messenger_mini/features/file/media_repository.dart';
import 'package:messenger_mini/features/user/image_source_picker.dart';

import 'harness.dart';

class FakeAttachmentPicker implements AttachmentPicker {
  FakeAttachmentPicker({this.image, this.file});

  final PickedImage? image;
  final PickedImage? file;
  final calls = <String>[];

  @override
  Future<PickedImage?> pickImage({required bool camera}) async {
    calls.add(camera ? 'camera' : 'gallery');
    return image;
  }

  @override
  Future<PickedImage?> pickFile() async {
    calls.add('file');
    return file;
  }
}

Finder _list() => find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;

Future<TestApp> _pumpChat(WidgetTester tester, {ScreenConfig config = const ScreenConfig('411x891', Size(411, 891)), int id = 11, AttachmentPicker? picker, FakeBackend? backend}) {
  final fake = backend ?? FakeBackend();
  return pumpScreen(tester, ChatPage(conversation: fake.conversation(id), attachmentPicker: picker),
      config: config, backend: fake);
}

void main() {
  group('Đính kèm', () {
    screenTest('bottom sheet đính kèm', (tester, config) async {
      await _pumpChat(tester, config: config, id: 10);
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      expect(find.text('Ảnh từ thư viện'), findsOneWidget);
      expect(find.text('Chụp ảnh'), findsOneWidget);
      expect(find.text('Tệp'), findsOneWidget);
    });

    screenTest('ảnh đang tải lên', (tester, config) async {
      final picker = FakeAttachmentPicker(image: PickedImage(name: 'a.png', bytes: Uint8List.fromList(kTinyPng), mimeType: 'image/png'));
      final backend = FakeBackend()..r2PutStatus = 500;
      await _pumpChat(tester, config: config, id: 10, picker: picker, backend: backend);
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      await tester.tap(find.text('Ảnh từ thư viện'));
      await pumpFrames(tester);
      // The PUT fails: the bubble stays with retry / remove.
      expect(find.byType(PendingAttachmentBubble), findsOneWidget);
      expect(find.text('Gửi lỗi · chạm để thử lại'), findsOneWidget);
    });

    testWidgets('sending a picture: upload, attach, then the bubble becomes the message', (tester) async {
      final picker = FakeAttachmentPicker(image: PickedImage(name: 'a.png', bytes: Uint8List.fromList(kTinyPng), mimeType: 'image/png'));
      final app = await _pumpChat(tester, id: 10, picker: picker);
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      await tester.tap(find.text('Chụp ảnh'));
      await pumpFrames(tester);
      expect(picker.calls, ['camera']);
      final paths = app.backend.requests.map((r) => '${r.method} ${r.url.host == 'r2.example.com' ? 'R2' : r.url.path}');
      expect(paths, containsAllInOrder(['POST /api/v1/files', 'PUT R2', 'POST /api/v1/conversations/10/attachments']));
      final attach = app.backend.requests.lastWhere((r) => r.url.path.endsWith('/attachments'));
      expect(jsonDecode(attach.body), {'conversationId': 10, 'fileId': 99, 'type': 'IMAGE'});
      expect(find.byType(PendingAttachmentBubble), findsNothing);
      // The echo over STOMP is the same message: no duplicate.
      app.realtime.debugEmit(ChatMessage.fromJson({
        ...jsonDecode((await app.backend.client.post(attach.url, body: attach.body)).body) as Map<String, dynamic>,
      }));
      await pumpFrames(tester, frames: 2);
      final state = tester.state(find.byType(ChatPage)) as dynamic;
      expect(state.debugMessageCount, 11);
    });

    testWidgets('a file of a type the backend refuses is rejected with a message', (tester) async {
      final picker = FakeAttachmentPicker(file: PickedImage(name: 'video.mp4', bytes: Uint8List(10)));
      final app = await _pumpChat(tester, id: 10, picker: picker);
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      await tester.tap(find.text('Tệp'));
      await pumpFrames(tester);
      expect(find.text('Định dạng tệp này chưa được hỗ trợ.'), findsOneWidget);
      expect(app.backend.requests.where((r) => r.url.path == '/api/v1/files'), isEmpty);
    });

    testWidgets('cancelling a failed upload removes the bubble', (tester) async {
      final picker = FakeAttachmentPicker(file: PickedImage(name: 'notes.txt', bytes: Uint8List(10), mimeType: 'text/plain'));
      final backend = FakeBackend()..r2PutStatus = 500;
      await _pumpChat(tester, id: 10, picker: picker, backend: backend);
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      await tester.tap(find.text('Tệp'));
      await pumpFrames(tester);
      expect(find.text('Tải tệp lên không thành công, vui lòng thử lại.'), findsOneWidget);
      await tester.tap(find.byTooltip('Bỏ tệp này'));
      await pumpFrames(tester);
      expect(find.byType(PendingAttachmentBubble), findsNothing);
    });
  });

  group('Ảnh và file trong chat', () {
    screenTest('ảnh dọc, ảnh ngang, file tên dài', (tester, config) async {
      await _pumpChat(tester, config: config);
      final longName = find.byWidgetPredicate((w) => w is AttachmentFile && w.attachment.originalName.startsWith('bien-ban'));
      Finder image(int id) => find.byWidgetPredicate((w) => w is AttachmentImage && w.attachment.fileId == id);
      Finder file(int id) => find.byWidgetPredicate((w) => w is AttachmentFile && w.attachment.fileId == id);
      for (final f in [file(2), image(1), image(4), longName]) {
        await tester.scrollUntilVisible(f, 200, scrollable: _list());
        expect(f, findsWidgets);
      }
    });

    testWidgets('images ask for a download URL, not the object key', (tester) async {
      final app = await _pumpChat(tester);
      await tester.scrollUntilVisible(find.byType(AttachmentImage), 200, scrollable: _list());
      await pumpFrames(tester);
      expect(app.backend.requests.any((r) => r.url.path == '/api/v1/files/1/download' || r.url.path == '/api/v1/files/4/download'), isTrue);
    });

    testWidgets('tapping a file downloads it and opens it in another app', (tester) async {
      final app = await _pumpChat(tester);
      final card = find.byType(AttachmentFile).first;
      await tester.scrollUntilVisible(card, 200, scrollable: _list());
      await tester.tap(card);
      // Real file I/O needs the real event loop.
      for (var i = 0; i < 5 && app.opener.opened.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(app.opener.opened.single, endsWith('2-bao-cao-tuan-12-nhom-do-an-mobile.pdf'));
      expect(app.backend.requests.any((r) => r.url.path == '/api/v1/files/2/download'), isTrue);
    });
  });

  group('Xem ảnh', () {
    screenTest('màn xem ảnh', (tester, config) async {
      await _pumpChat(tester, config: config);
      final viewer = tester.element(find.byType(ChatPage));
      Navigator.of(viewer).push(MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<MediaRepository>.value(
          value: Provider.of<MediaRepository>(viewer, listen: false),
          child: ImageViewerPage(attachment: Attachment(id: 1, fileId: 1, originalName: 'so-do.jpg')),
        ),
      ));
      await pumpFrames(tester);
      Finder inViewer(Finder f) => find.descendant(of: find.byType(ImageViewerPage), matching: f);
      expect(inViewer(find.byType(InteractiveViewer)), findsOneWidget);
      expect(inViewer(find.byTooltip('Đóng')), findsOneWidget);
      expect(inViewer(find.byTooltip('Tải về')), findsOneWidget);
    });
  });

  group('Ảnh và file đã chia sẻ', () {
    Future<void> pumpInfo(WidgetTester tester, ScreenConfig config, FakeBackend fake, int id) async {
      final app = await pumpScreen(tester, const SizedBox(), config: config, backend: fake);
      final ctx = tester.element(find.byType(SizedBox).first);
      final store = app.store ?? Provider.of<ChatStore>(ctx, listen: false);
      Navigator.of(ctx).push(MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(value: store, child: ConversationInfoPage(conversation: fake.conversation(id))),
      ));
      await pumpFrames(tester);
    }

    screenTest('có dữ liệu', (tester, config) async {
      final fake = FakeBackend();
      await pumpInfo(tester, config, fake, 11);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.byType(SegmentedButton<bool>), 200, scrollable: list);
      expect(find.text('Ảnh (2)'), findsWidgets);
      expect(find.byType(AttachmentImage), findsNWidgets(2));
      await tester.ensureVisible(find.text('File (2)'));
      await tester.pump();
      await tester.tap(find.text('File (2)'));
      await pumpFrames(tester);
      await tester.scrollUntilVisible(
          find.byWidgetPredicate((w) => w is AttachmentFile && w.attachment.fileId == 6), 200, scrollable: list);
      expect(find.byType(AttachmentFile), findsNWidgets(2));
      expect(fake.requests.any((r) => r.url.queryParameters['size'] == '100'), isTrue);
    });

    screenTest('rỗng', (tester, config) async {
      final fake = FakeBackend();
      await pumpInfo(tester, config, fake, 12);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Chưa có ảnh nào'), 200, scrollable: list);
      await tester.ensureVisible(find.text('File (0)'));
      await tester.pump();
      await tester.tap(find.text('File (0)'));
      await pumpFrames(tester);
      expect(find.text('Chưa có file nào'), findsOneWidget);
    });
  });
}
