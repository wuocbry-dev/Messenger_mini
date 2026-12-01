import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/auth/auth_pages.dart';
import 'package:messenger_mini/features/auth/password_pages.dart';
import 'package:messenger_mini/features/user/edit_profile_page.dart';
import 'package:messenger_mini/features/user/image_source_picker.dart';

import 'harness.dart';

/// Returns a fixed image, or null to mimic the user cancelling.
class FakePicker implements ImageSourcePicker {
  FakePicker({this.image});

  final PickedImage? image;
  final calls = <bool>[];

  @override
  Future<PickedImage?> pick({required bool camera}) async {
    calls.add(camera);
    return image;
  }
}

/// A 1×1 PNG, so the preview decodes.
final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='));

AppUser _meWithAvatar() => AppUser.fromJson({
      ...meJson,
      'avatarObjectKey': 'messenger/u1/old.png',
      // An unreachable URL: the avatar falls back to initials in tests.
      'avatarUrl': null,
    });

Finder _button(String label) => find.widgetWithText(FilledButton, label);

bool _enabled(WidgetTester tester, String label) => tester.widget<FilledButton>(_button(label)).onPressed != null;

Iterable<String> _calls(FakeBackend b) => b.requests.map((r) => '${r.method} ${r.url.host == 'r2.example.com' ? 'R2' : r.url.path}');

void main() {
  test('reset token is read from a pasted link or a bare token', () {
    expect(parseResetToken('  abc123  '), 'abc123');
    expect(parseResetToken('https://chat.example.com/reset-password?token=abc-123_X'), 'abc-123_X');
    expect(parseResetToken('http://localhost:5173/reset-password?foo=1&token=t%2Bz&x=2'), 't+z');
    expect(parseResetToken(''), '');
  });

  group('Quên mật khẩu', () {
    screenTest('form', (tester, config) async {
      await pumpScreen(tester, const ForgotPasswordPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      expect(find.text('Quên mật khẩu'), findsOneWidget);
      expect(find.text('Tôi đã có mã'), findsOneWidget);
      await tester.ensureVisible(_button('Gửi liên kết'));
      await tester.tap(_button('Gửi liên kết'));
      await tester.pump();
      expect(find.text('Email không hợp lệ'), findsOneWidget);
    });

    screenTest('đã gửi: thông báo trung tính', (tester, config) async {
      final app = await pumpScreen(tester, const ForgotPasswordPage(initialEmail: 'an@example.com'),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      await tester.ensureVisible(_button('Gửi liên kết'));
      await tester.tap(_button('Gửi liên kết'));
      await pumpFrames(tester);
      expect(find.text('Kiểm tra email của bạn'), findsOneWidget);
      expect(find.textContaining('Nếu an@example.com đã đăng ký'), findsOneWidget);
      expect(find.text('Nhập mã đặt lại'), findsOneWidget);
      final sent = app.backend.requests.single;
      expect(sent.url.path, '/api/v1/auth/password/forgot');
      expect(jsonDecode(sent.body), {'email': 'an@example.com'});
    });

    testWidgets('login link carries a typed email over', (tester) async {
      await pumpScreen(tester, const LoginPage(), authStatus: AuthStatus.signedOut, withStore: false);
      await tester.enterText(find.byType(TextFormField).first, ' an@example.com ');
      await tester.tap(find.text('Quên mật khẩu?'));
      await pumpFrames(tester);
      expect(find.widgetWithText(TextFormField, 'an@example.com'), findsOneWidget);
    });

    testWidgets('change-password flow from Settings', (tester) async {
      await pumpScreen(tester, const ForgotPasswordPage(initialEmail: 'minhanh@example.com', changingPassword: true),
          withStore: false);
      expect(find.text('Đổi mật khẩu'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'minhanh@example.com'), findsOneWidget);
    });
  });

  group('Đặt mật khẩu mới', () {
    screenTest('form và lỗi validate', (tester, config) async {
      await pumpScreen(tester, const ResetPasswordPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      await tester.ensureVisible(_button('Đặt mật khẩu mới'));
      await tester.tap(_button('Đặt mật khẩu mới'));
      await tester.pump();
      expect(find.text('Dán liên kết hoặc mã từ email'), findsOneWidget);
      expect(find.text('Từ 8 đến 72 ký tự'), findsWidgets);
    });

    testWidgets('mismatched confirmation is rejected and nothing is sent', (tester) async {
      final app = await pumpScreen(tester, const ResetPasswordPage(), authStatus: AuthStatus.signedOut, withStore: false);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'good-token');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass124');
      await tester.tap(_button('Đặt mật khẩu mới'));
      await tester.pump();
      expect(find.text('Mật khẩu nhập lại không khớp'), findsOneWidget);
      expect(app.backend.requests, isEmpty);
    });

    testWidgets('pasting the email link sends only the token', (tester) async {
      final app = await pumpScreen(tester, const ResetPasswordPage(), authStatus: AuthStatus.signedOut, withStore: false);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          return {'text': 'http://localhost:5173/reset-password?token=good-token'};
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

      await tester.tap(find.byTooltip('Dán'));
      await tester.pump();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await tester.tap(_button('Đặt mật khẩu mới'));
      await pumpFrames(tester);

      final sent = app.backend.requests.single;
      expect(sent.url.path, '/api/v1/auth/password/reset');
      expect(jsonDecode(sent.body), {'token': 'good-token', 'newPassword': 'newpass123'});
      expect(find.text('Đã đặt mật khẩu mới. Hãy đăng nhập lại.'), findsOneWidget);
    });

    testWidgets('an expired token shows the Vietnamese error', (tester) async {
      await pumpScreen(tester, const ResetPasswordPage(), authStatus: AuthStatus.signedOut, withStore: false);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'old-token');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await tester.tap(_button('Đặt mật khẩu mới'));
      await pumpFrames(tester);
      expect(find.text('Mã đặt lại mật khẩu không đúng hoặc đã hết hạn.'), findsOneWidget);
    });

    testWidgets('changing the password while signed in signs out locally', (tester) async {
      final app = await pumpScreen(tester, const ResetPasswordPage(changingPassword: true), withStore: false);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'good-token');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await tester.tap(_button('Đặt mật khẩu mới'));
      await pumpFrames(tester);
      expect(app.auth.status, AuthStatus.signedOut);
      expect(app.auth.me, isNull);
    });
  });

  group('Sửa hồ sơ', () {
    screenTest('màn và nút Lưu tắt khi chưa đổi', (tester, config) async {
      await pumpScreen(tester, EditProfilePage(picker: FakePicker()), config: config, withStore: false);
      expect(find.text('@minhanh'), findsOneWidget);
      expect(find.bySemanticsLabel('Đổi ảnh đại diện'), findsOneWidget);
      await tester.ensureVisible(_button('Lưu'));
      expect(_enabled(tester, 'Lưu'), isFalse);
    });

    screenTest('bottom sheet chọn ảnh', (tester, config) async {
      await pumpScreen(tester, EditProfilePage(picker: FakePicker()), config: config, withStore: false, me: _meWithAvatar());
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      expect(find.text('Chụp ảnh'), findsOneWidget);
      expect(find.text('Chọn từ thư viện'), findsOneWidget);
      expect(find.text('Gỡ ảnh'), findsOneWidget);
    });

    testWidgets('no "Gỡ ảnh" when there is no photo', (tester) async {
      await pumpScreen(tester, EditProfilePage(picker: FakePicker()), withStore: false);
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      expect(find.text('Gỡ ảnh'), findsNothing);
    });

    testWidgets('Lưu turns on when the name changes and off when it is undone or empty', (tester) async {
      await pumpScreen(tester, EditProfilePage(picker: FakePicker()), withStore: false);
      final field = find.byType(TextFormField);
      await tester.enterText(field, 'Minh Anh');
      await tester.pump();
      expect(_enabled(tester, 'Lưu'), isTrue);
      await tester.enterText(field, ' Trần Minh Anh ');
      await tester.pump();
      expect(_enabled(tester, 'Lưu'), isFalse, reason: 'same name after trimming');
      await tester.enterText(field, '   ');
      await tester.pump();
      expect(_enabled(tester, 'Lưu'), isFalse);
    });

    testWidgets('saving a new photo uploads it, then patches the profile with its key', (tester) async {
      final picker = FakePicker(image: PickedImage(name: 'me.jpg', bytes: _png, mimeType: 'image/jpeg'));
      final app = await pumpScreen(tester, EditProfilePage(picker: picker), withStore: false);
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      await tester.tap(find.text('Chọn từ thư viện'));
      await pumpFrames(tester);
      expect(picker.calls, [false]);
      expect(_enabled(tester, 'Lưu'), isTrue);

      await tester.tap(_button('Lưu'));
      await pumpFrames(tester);

      expect(_calls(app.backend), ['POST /api/v1/files', 'PUT R2', 'PATCH /api/v1/users/me/profile']);
      final patch = app.backend.requests.last;
      expect(jsonDecode(patch.body), {'displayName': 'Trần Minh Anh', 'avatarObjectKey': 'messenger/u1/new-avatar.jpg'});
      expect(app.auth.me!.avatarObjectKey, 'messenger/u1/new-avatar.jpg');
      expect(find.text('Đã lưu hồ sơ.'), findsOneWidget);
    });

    testWidgets('removing the photo sends an empty key', (tester) async {
      final app = await pumpScreen(tester, EditProfilePage(picker: FakePicker()), withStore: false, me: _meWithAvatar());
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      await tester.tap(find.text('Gỡ ảnh'));
      await pumpFrames(tester);
      await tester.tap(_button('Lưu'));
      await pumpFrames(tester);
      expect(_calls(app.backend), ['PATCH /api/v1/users/me/profile']);
      expect(jsonDecode(app.backend.requests.single.body)['avatarObjectKey'], '');
      expect(app.auth.me!.avatarObjectKey, isNull);
    });

    testWidgets('renaming keeps the current photo key', (tester) async {
      final app = await pumpScreen(tester, EditProfilePage(picker: FakePicker()), withStore: false, me: _meWithAvatar());
      await tester.enterText(find.byType(TextFormField), 'Minh Anh');
      await tester.pump();
      await tester.tap(_button('Lưu'));
      await pumpFrames(tester);
      expect(jsonDecode(app.backend.requests.single.body),
          {'displayName': 'Minh Anh', 'avatarObjectKey': 'messenger/u1/old.png'});
    });

    testWidgets('a failed upload keeps the page open with an error', (tester) async {
      final backend = FakeBackend()..r2PutStatus = 403;
      final picker = FakePicker(image: PickedImage(name: 'me.png', bytes: _png, mimeType: 'image/png'));
      final app = await pumpScreen(tester, EditProfilePage(picker: picker), withStore: false, backend: backend);
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      await tester.tap(find.text('Chụp ảnh'));
      await pumpFrames(tester);
      await tester.tap(_button('Lưu'));
      await pumpFrames(tester);
      expect(find.text('Tải tệp lên không thành công, vui lòng thử lại.'), findsOneWidget);
      expect(_calls(app.backend), ['POST /api/v1/files', 'PUT R2']);
      expect(_enabled(tester, 'Lưu'), isTrue, reason: 'can retry');
    });

    testWidgets('an unsupported picked file is refused before upload', (tester) async {
      final picker = FakePicker(image: PickedImage(name: 'IMG_1.heic', bytes: _png));
      final app = await pumpScreen(tester, EditProfilePage(picker: picker), withStore: false);
      await tester.tap(find.bySemanticsLabel('Đổi ảnh đại diện'));
      await pumpFrames(tester);
      await tester.tap(find.text('Chọn từ thư viện'));
      await pumpFrames(tester);
      expect(find.text('Định dạng tệp này chưa được hỗ trợ.'), findsOneWidget);
      expect(_enabled(tester, 'Lưu'), isFalse);
      expect(app.backend.requests, isEmpty);
    });
  });
}
