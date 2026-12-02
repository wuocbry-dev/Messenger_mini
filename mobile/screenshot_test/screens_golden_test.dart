// Screenshots for self-review (UI-GUIDE §7.2). Not part of `flutter test`.
//
//   flutter test screenshot_test --update-goldens
//
// PNGs land in screenshot_test/goldens/ (git-ignored). Open each one and
// check margins, spacing, clipped text, colors and dark mode.
@Tags(['screenshot'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart' show AppUser, Attachment, CallInfo, Conversation;
import 'package:messenger_mini/features/call/call_device.dart' show PermissionOutcome;
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/auth/auth_pages.dart';
import 'package:messenger_mini/features/auth/password_pages.dart';
import 'package:messenger_mini/features/chat/attachment_picker.dart';
import 'package:messenger_mini/features/chat/attachment_widgets.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/chat/conversation_info_page.dart';
import 'package:messenger_mini/features/chat/people_picker_page.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/features/user/edit_profile_page.dart';
import 'package:messenger_mini/features/user/image_source_picker.dart';
import 'package:messenger_mini/main.dart';
import 'package:messenger_mini/shared/ui/ui.dart' show UserTile;

import '../test/ui/group_calls_test.dart' as g;
import '../test/ui/harness.dart';

/// Loads every font in the app's FontManifest (Inter, Material icons) so the
/// screenshots show real glyphs instead of test boxes.
Future<void> loadAppFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

const _light = ScreenConfig('light', Size(411, 891));
const _small = ScreenConfig('small', Size(360, 640));
const _dark = ScreenConfig('dark', Size(411, 891), dark: true);

/// Registers a light and a dark screenshot named `<name>_<theme>.png`.
void shot(String name, Future<void> Function(WidgetTester tester, ScreenConfig config) build) {
  for (final config in [_light, _dark]) {
    testWidgets('$name ${config.name}', (tester) async {
      await build(tester, config);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${name}_${config.name}.png'));
    });
  }
}

Conversation _directPlaceholder() => Conversation.fromJson({
      'id': 10,
      'type': 'DIRECT',
      'members': [
        {'userId': 1, 'username': 'minhanh', 'displayName': 'Trần Minh Anh'},
        {'userId': 2, 'username': 'an.nguyen', 'displayName': 'Nguyễn Văn An'},
      ],
    });

final _photo = Attachment(id: 1, fileId: 4, originalName: 'phong-canh.png', mimeType: 'image/png');

CallInfo _incoming(FakeBackend fake, {required bool video}) => CallInfo.fromJson({
      ...fake.callJson(88, caller: 2, callee: 1, video: video),
      'callId': 88,
      'type': 'INCOMING',
      'actorId': 2,
    });

/// Lets real image decoding finish (it runs outside the fake clock).
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await pumpFrames(tester, frames: 3);
  }
}

class _FakeAttachmentPicker implements AttachmentPicker {
  _FakeAttachmentPicker({this.image, this.file});

  final PickedImage? image;
  final PickedImage? file;

  @override
  Future<PickedImage?> pickImage({required bool camera}) async => image;

  @override
  Future<PickedImage?> pickFile() async => file;
}

class _FakePicker implements ImageSourcePicker {
  _FakePicker([this.image]);

  final PickedImage? image;

  @override
  Future<PickedImage?> pick({required bool camera}) async => image;
}

void main() {
  setUpAll(loadAppFonts);

  shot('01_login', (tester, config) async {
    await pumpScreen(tester, const LoginPage(), config: config, authStatus: AuthStatus.signedOut, withStore: false);
  });

  shot('02_login_errors', (tester, config) async {
    await pumpScreen(tester, const LoginPage(), config: config, authStatus: AuthStatus.signedOut, withStore: false);
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await pumpFrames(tester); // let the error text fade in
  });

  shot('03_register', (tester, config) async {
    await pumpScreen(tester, const RegisterPage(), config: config, authStatus: AuthStatus.signedOut, withStore: false);
  });

  shot('06_forgot_password', (tester, config) async {
    await pumpScreen(tester, const ForgotPasswordPage(),
        config: config, authStatus: AuthStatus.signedOut, withStore: false);
  });

  shot('07_forgot_password_sent', (tester, config) async {
    await pumpScreen(tester, const ForgotPasswordPage(initialEmail: 'minhanh@example.com'),
        config: config, authStatus: AuthStatus.signedOut, withStore: false);
    await tester.tap(find.widgetWithText(FilledButton, 'Gửi liên kết'));
    await pumpFrames(tester);
  });

  shot('08_reset_password_errors', (tester, config) async {
    await pumpScreen(tester, const ResetPasswordPage(),
        config: config, authStatus: AuthStatus.signedOut, withStore: false);
    await tester.enterText(find.byType(TextFormField).at(1), 'abc');
    await tester.tap(find.widgetWithText(FilledButton, 'Đặt mật khẩu mới'));
    await pumpFrames(tester);
  });

  shot('04_splash', (tester, config) async {
    await pumpScreen(tester, const SplashScreen(), config: config, withStore: false, settle: false);
  });

  shot('05_offline', (tester, config) async {
    await pumpScreen(tester, const AuthGate(), config: config, authStatus: AuthStatus.offline, withStore: false);
  });

  shot('10_chats', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    emitTyping(app, 12, 4);
    await pumpFrames(tester, frames: 2);
  });

  shot('11_chats_loading', (tester, config) async {
    await pumpScreen(tester, const HomePage(), config: config, settle: false);
  });

  shot('12_chats_empty', (tester, config) async {
    await pumpScreen(tester, const HomePage(), config: config, backend: FakeBackend(mode: FakeMode.empty));
  });

  shot('13_chats_error_offline', (tester, config) async {
    await pumpScreen(tester, const HomePage(),
        config: config, backend: FakeBackend(mode: FakeMode.error), connected: false);
  });

  shot('20_people', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 1), config: config);
  });

  shot('21_people_empty', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 1),
        config: config, backend: FakeBackend(mode: FakeMode.empty));
  });

  shot('30_settings', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
  });

  shot('31_settings_theme_sheet', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
    await tester.tap(find.text('Giao diện'));
    await pumpFrames(tester);
  });

  shot('32_settings_logout_dialog', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
    await tester.tap(find.text('Đăng xuất'));
    await pumpFrames(tester);
  });

  shot('33_settings_notifications_off', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
    await app.notifications.setEnabled(false);
    await pumpFrames(tester);
  });

  shot('34_edit_profile', (tester, config) async {
    await pumpScreen(tester, EditProfilePage(picker: _FakePicker()), config: config, withStore: false);
  });

  shot('35_edit_profile_photo_sheet', (tester, config) async {
    await pumpScreen(tester, EditProfilePage(picker: _FakePicker()),
        config: config, withStore: false, me: AppUser.fromJson({...meJson, 'avatarObjectKey': 'k'}));
    await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
    await pumpFrames(tester);
  });

  shot('36_edit_profile_changed', (tester, config) async {
    final bytes = File('screenshot_test/fixtures/avatar.png').readAsBytesSync();
    await pumpScreen(tester, EditProfilePage(picker: _FakePicker(PickedImage(name: 'a.png', bytes: bytes))),
        config: config, withStore: false);
    await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
    await pumpFrames(tester);
    await tester.tap(find.text('Chọn từ thư viện'));
    await pumpFrames(tester);
    await tester.enterText(find.byType(TextFormField), 'Minh Anh');
    // Decode the picked image outside the fake clock so it shows up.
    await tester.runAsync(() => precacheImage(MemoryImage(bytes), tester.element(find.byType(EditProfilePage))));
    await pumpFrames(tester);
  });

  shot('40_chat_direct', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(10)), config: config, backend: fake);
    // Show the time under one bubble.
    await tester.tap(find.text('Phần màn chat tới đâu rồi?'));
    await pumpFrames(tester);
  });

  shot('41_chat_group_typing_offline', (tester, config) async {
    final fake = FakeBackend();
    final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)),
        config: config, backend: fake, connected: false);
    emitTyping(app, 11, 3);
    await pumpFrames(tester, frames: 2);
  });

  shot('44_chat_group_all_types', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
    // Scroll up to the calls and the image.
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Cuộc gọi nhóm thoại bị nhỡ'), 200, scrollable: list);
    await tester.drag(list, const Offset(0, 220));
    await pumpFrames(tester);
  });

  shot('45_chat_group_older', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.textContaining('đã tạo nhóm'), 300, scrollable: list);
    await pumpFrames(tester);
  });

  shot('50_new_group_picker', (tester, config) async {
    await pumpScreen(tester, const HomePage(), config: config);
    await tester.tap(find.byTooltip('Soạn tin'));
    await pumpFrames(tester);
    await tester.tap(find.text('Tạo nhóm mới'));
    await pumpFrames(tester);
    await tester.tap(find.widgetWithText(UserTile, 'Nguyễn Văn An'));
    await tester.tap(find.widgetWithText(UserTile, 'Trần Thị Bình'));
    await pumpFrames(tester, frames: 20); // let the tap ripples fade
  });

  shot('51_compose_sheet', (tester, config) async {
    await pumpScreen(tester, const HomePage(), config: config);
    await tester.tap(find.byTooltip('Soạn tin'));
    await pumpFrames(tester);
  });

  shot('52_info_direct', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ConversationInfoPage(conversation: fake.conversation(10)), config: config, backend: fake);
  });

  shot('53_info_group', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ConversationInfoPage(conversation: fake.conversation(11)), config: config, backend: fake);
  });

  shot('54_add_members', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, PeoplePickerPage.addTo(conversation: fake.conversation(11)), config: config, backend: fake);
  });

  shot('46_chat_images_and_files', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(
        find.byWidgetPredicate((w) => w is AttachmentImage && w.attachment.fileId == 4), 200, scrollable: list);
    await tester.drag(list, const Offset(0, -120));
    await settleImages(tester);
  });

  shot('47_chat_long_file_name', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(
        find.byWidgetPredicate((w) => w is AttachmentFile && w.attachment.fileId == 6), 200, scrollable: list);
    await settleImages(tester);
  });

  shot('48_attach_sheet', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(10)), config: config, backend: fake);
    await tester.tap(find.byTooltip('Đính kèm'));
    await pumpFrames(tester);
  });

  shot('49_chat_uploading', (tester, config) async {
    final fake = FakeBackend()..holdUpload = Completer<void>();
    final photo = File('screenshot_test/fixtures/photo_landscape.png').readAsBytesSync();
    final picker = _FakeAttachmentPicker(
      image: PickedImage(name: 'phong-canh.png', bytes: photo, mimeType: 'image/png'),
      file: PickedImage(name: 'slide-thuyet-trinh-nhom.pdf', bytes: Uint8List(320000), mimeType: 'application/pdf'),
    );
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(10), attachmentPicker: picker),
        config: config, backend: fake);
    for (final label in ['Tệp', 'Ảnh từ thư viện']) {
      await tester.tap(find.byTooltip('Đính kèm'));
      await pumpFrames(tester);
      await tester.tap(find.text(label));
      await pumpFrames(tester);
    }
    await settleImages(tester);
    fake.holdUpload!.complete();
  });

  shot('55_image_viewer', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ImageViewerPage(attachment: _photo), config: config, backend: fake, withStore: false);
    await settleImages(tester);
  });

  shot('56_shared_media', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ConversationInfoPage(conversation: fake.conversation(11)), config: config, backend: fake);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byType(SegmentedButton<bool>), 300, scrollable: list);
    await tester.drag(list, const Offset(0, -200));
    await settleImages(tester);
  });

  shot('57_shared_files', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ConversationInfoPage(conversation: fake.conversation(11)), config: config, backend: fake);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byType(SegmentedButton<bool>), 300, scrollable: list);
    await tester.ensureVisible(find.text('File (2)'));
    await tester.tap(find.text('File (2)'));
    await tester.drag(list, const Offset(0, -200));
    await pumpFrames(tester);
  });

  shot('58_shared_media_empty', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ConversationInfoPage(conversation: fake.conversation(12)), config: config, backend: fake);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Chưa có ảnh nào'), 300, scrollable: list);
    await pumpFrames(tester);
  });

  shot('60_call_incoming_voice', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    emitEvent(app, _incoming(app.backend, video: false));
    await pumpFrames(tester, frames: 4);
  });

  shot('61_call_incoming_video', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    emitEvent(app, _incoming(app.backend, video: true));
    await pumpFrames(tester, frames: 4);
  });

  shot('62_call_outgoing_voice', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
    await pumpFrames(tester);
  });

  shot('63_call_in_voice', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
    app.calls.onRemoteJoined(2);
    await app.calls.toggleSpeaker();
    await app.calls.toggleMute();
    await pumpFrames(tester);
  });

  shot('64_call_video', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    await app.calls.startCall(conversationId: 10, calleeId: 2, video: true);
    app.calls
      ..onRemoteJoined(2)
      ..onRemoteVideo(2, true);
    await pumpFrames(tester);
  });

  shot('65_call_minimized', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    await app.calls.startCall(conversationId: 10, calleeId: 2, video: false);
    app.calls
      ..onRemoteJoined(2)
      ..minimize();
    await pumpFrames(tester);
  });

  shot('66_calls_tab', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
  });

  shot('67_calls_tab_empty', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config, backend: FakeBackend(mode: FakeMode.empty));
  });

  shot('68_call_permission_dialog', (tester, config) async {
    final fake = FakeBackend();
    final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(10)), config: config, backend: fake);
    app.permissions.microphone = PermissionOutcome.permanentlyDenied;
    await tester.tap(find.byTooltip('Gọi thoại'));
    await pumpFrames(tester);
  });

  // ── Group calls (P6) ──
  for (final n in [2, 3, 5, 8]) {
    shot('7${[2, 3, 5, 8].indexOf(n)}_group_call_$n', (tester, config) async {
      final app = await g.pumpGroupCall(tester, config, n);
      app.calls
        ..onSpeaking({2})
        ..onRemoteMuted(3, true);
      await pumpFrames(tester);
    });
  }

  for (final n in [5, 8]) {
    testWidgets('group call $n small', (tester) async {
      final app = await g.pumpGroupCall(tester, _small, n);
      app.calls.onSpeaking({2});
      await pumpFrames(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/7${n == 5 ? 2 : 3}_group_call_${n}_small.png'));
    });
  }

  shot('74_group_participants_sheet', (tester, config) async {
    final app = await g.pumpGroupCall(tester, config, 5);
    emitEvent(app, g.groupEvent(app.backend, 'PARTICIPANT_DECLINED',
        {1: 'JOINED', 2: 'JOINED', 3: 'JOINED', 4: 'DECLINED', 5: 'INVITED', 7: 'LEFT'}, actor: 4));
    app.calls.onRemoteMuted(3, true);
    await pumpFrames(tester, frames: 3);
    await tester.tap(find.byTooltip('Người tham gia'));
    await pumpFrames(tester);
  });

  shot('75_call_add_people', (tester, config) async {
    final fake = FakeBackend();
    final app = await pumpScreen(tester, ChatPage(conversation: fake.conversation(10)), config: config, backend: fake);
    await tester.tap(find.byTooltip('Gọi thoại'));
    await pumpFrames(tester);
    emitEvent(app, CallInfo.fromJson({
      ...fake.callJson(77, caller: 1, callee: 2, status: 'ACCEPTED', calleeState: 'JOINED'),
      'callId': 77,
      'type': 'ACCEPTED',
      'actorId': 2,
    }));
    await pumpFrames(tester, frames: 3);
    await tester.tap(find.bySemanticsLabel('Thêm người'));
    await pumpFrames(tester);
    await tester.tap(find.text('Võ Minh Em'));
    await pumpFrames(tester);
  });

  shot('76_chat_join_banner', (tester, config) async {
    final fake = FakeBackend();
    fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED', 5: 'JOINED'})];
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(11)), config: config, backend: fake);
  });

  shot('77_chats_in_call_chip', (tester, config) async {
    final fake = FakeBackend();
    fake.joinableCalls = [fake.groupCallJson(95, caller: 3, people: {3: 'JOINED', 4: 'JOINED'})];
    await pumpScreen(tester, const HomePage(), config: config, backend: fake);
  });

  shot('78_group_call_incoming', (tester, config) async {
    final app = await pumpScreen(tester, const HomePage(), config: config);
    emitEvent(app, g.groupEvent(app.backend, 'INCOMING', {3: 'JOINED', 4: 'JOINED', 1: 'INVITED', 5: 'INVITED'},
        id: 96, caller: 3, actor: 4));
    await pumpFrames(tester, frames: 4);
  });

  shot('79_group_call_minimized', (tester, config) async {
    final app = await g.pumpGroupCall(tester, config, 4);
    app.calls.minimize();
    await pumpFrames(tester);
  });

  shot('42_chat_empty', (tester, config) async {
    await pumpScreen(tester, ChatPage(conversation: _directPlaceholder()),
        config: config, backend: FakeBackend(mode: FakeMode.empty));
  });

  shot('43_chat_composer_text', (tester, config) async {
    final fake = FakeBackend();
    await pumpScreen(tester, ChatPage(conversation: fake.conversation(10)), config: config, backend: fake);
    await tester.enterText(find.byType(TextField), 'Ok, 7 giờ tối gặp nhau ở quán cũ nhé.\nNhớ mang laptop');
    await pumpFrames(tester); // the send button color animates in
  });
}
