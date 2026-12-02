import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/auth/auth_pages.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/chat/message_widgets.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/main.dart';
import 'package:messenger_mini/shared/ui/ui.dart';

import 'harness.dart';

/// Overflow checks for every screen in 3 configurations (UI-GUIDE §7.1).
void main() {
  group('Đăng nhập / đăng ký', () {
    screenTest('đăng nhập', (tester, config) async {
      await pumpScreen(tester, const LoginPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      expect(find.text('Messenger Mini'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
      expect(find.text('Đăng ký'), findsOneWidget);
    });

    screenTest('đăng nhập hiện lỗi validate', (tester, config) async {
      await pumpScreen(tester, const LoginPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pump();
      expect(find.text('Nhập mật khẩu'), findsOneWidget);
    });

    screenTest('đăng nhập khi bàn phím mở', (tester, config) async {
      // Keyboard takes ~40% of the screen.
      tester.view.viewInsets = FakeViewPadding(bottom: config.size.height * 0.4 * tester.view.devicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await pumpScreen(tester, const LoginPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      await tester.showKeyboard(find.byType(TextFormField).first);
      await tester.pump();
      // The main button is still reachable by scrolling.
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Đăng nhập').hitTestable(), findsOneWidget);
    });

    screenTest('đăng ký', (tester, config) async {
      await pumpScreen(tester, const RegisterPage(),
          config: config, authStatus: AuthStatus.signedOut, withStore: false);
      expect(find.text('Tạo tài khoản'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(4));
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.pump();
      expect(find.text('Nhập tên hiển thị'), findsOneWidget);
    });
  });

  group('Khởi động', () {
    screenTest('màn chờ', (tester, config) async {
      await pumpScreen(tester, const SplashScreen(), config: config, withStore: false, settle: false);
      expect(find.text('Messenger Mini'), findsOneWidget);
    });

    screenTest('mất kết nối máy chủ', (tester, config) async {
      final app = await pumpScreen(tester, const AuthGate(),
          config: config, authStatus: AuthStatus.offline, withStore: false);
      expect(app.auth.status, AuthStatus.offline);
      expect(find.text('Không kết nối được máy chủ'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  group('Tab Đoạn chat', () {
    screenTest('có dữ liệu', (tester, config) async {
      await pumpScreen(tester, const HomePage(), config: config);
      expect(find.text('Đoạn chat'), findsWidgets);
      expect(find.text('Nhóm đồ án Mobile'), findsOneWidget);
      expect(find.byType(ConversationTile), findsWidgets);
      expect(find.text('Đang kết nối lại…'), findsNothing);
    });

    screenTest('đang tải', (tester, config) async {
      await pumpScreen(tester, const HomePage(), config: config, settle: false);
      expect(find.byType(SkeletonList), findsWidgets);
      await pumpFrames(tester);
    });

    screenTest('rỗng', (tester, config) async {
      await pumpScreen(tester, const HomePage(), config: config, backend: FakeBackend(mode: FakeMode.empty));
      expect(find.text('Chưa có cuộc trò chuyện'), findsOneWidget);
      expect(find.text('Tìm bạn bè'), findsOneWidget);
    });

    screenTest('lỗi và mất kết nối', (tester, config) async {
      await pumpScreen(tester, const HomePage(),
          config: config, backend: FakeBackend(mode: FakeMode.error), connected: false);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.text('Đang kết nối lại…'), findsWidgets);
    });

    screenTest('đang có người soạn tin', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(), config: config);
      app.realtime.debugEmit(TypingEvent(conversationId: 10, senderId: 2, typing: true));
      await pumpFrames(tester, frames: 2);
      expect(find.text('đang soạn tin…'), findsOneWidget);
    });

    testWidgets('lọc theo tên và nút Tìm bạn bè chuyển tab', (tester) async {
      await pumpScreen(tester, const HomePage());
      await tester.enterText(find.byType(TextField).first, 'nhóm');
      await tester.pump();
      expect(find.text('Nhóm đồ án Mobile'), findsOneWidget);
      expect(find.text('Lê Hoàng Cường'), findsNothing);
    });

    testWidgets('badge số hội thoại chưa đọc', (tester) async {
      await pumpScreen(tester, const HomePage());
      // The chats with An and the project group end in a message I have not read.
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('2')), findsWidgets);
    });
  });

  group('Tab Mọi người', () {
    screenTest('có dữ liệu', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 1), config: config);
      // Section headers are drawn in upper case.
      expect(find.text('ĐANG HOẠT ĐỘNG (3)'), findsOneWidget);
      expect(find.text('TẤT CẢ (6)'), findsOneWidget);
      expect(find.byType(UserTile), findsWidgets);
    });

    screenTest('rỗng', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 1),
          config: config, backend: FakeBackend(mode: FakeMode.empty));
      expect(find.text('Chưa có ai khác'), findsOneWidget);
    });

    screenTest('lỗi', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 1),
          config: config, backend: FakeBackend(mode: FakeMode.error));
      expect(find.text('Thử lại'), findsOneWidget);
    });

    testWidgets('tìm kiếm có debounce 300ms', (tester) async {
      await pumpScreen(tester, const HomePage(initialTab: 1));
      await tester.enterText(find.byType(TextField).last, 'dung');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Nguyễn Văn An'), findsWidgets, reason: 'not filtered yet');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Phạm Thu Dung'), findsWidgets);
      expect(find.text('TẤT CẢ (1)'), findsOneWidget);
    });
  });

  group('Cài đặt', () {
    screenTest('thẻ hồ sơ và các nhóm', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
      expect(find.text('Trần Minh Anh'), findsOneWidget);
      expect(find.text('@minhanh'), findsOneWidget);
      expect(find.text('Giao diện'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Đăng xuất'), 100, scrollable: find.byType(Scrollable).last);
      expect(find.text('Đăng xuất'), findsOneWidget);
    });

    screenTest('chọn giao diện', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
      await tester.ensureVisible(find.text('Giao diện'));
      await pumpFrames(tester);
      await tester.tap(find.text('Giao diện'));
      await pumpFrames(tester);
      expect(find.text('Theo hệ thống'), findsWidgets);
      await tester.tap(find.text('Tối').last);
      await pumpFrames(tester);
      expect(app.theme.mode, ThemeMode.dark);
    });

    screenTest('xác nhận đăng xuất', (tester, config) async {
      final app = await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
      await tester.scrollUntilVisible(find.text('Đăng xuất'), 100, scrollable: find.byType(Scrollable).last);
      // Built is not enough: bring it out from under the tab bar.
      await tester.ensureVisible(find.text('Đăng xuất'));
      await pumpFrames(tester);
      await tester.tap(find.text('Đăng xuất'));
      await pumpFrames(tester);
      expect(find.text('Đăng xuất?'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await pumpFrames(tester);
      expect(app.auth.status, AuthStatus.signedIn);
    });

    screenTest('nhóm Tài khoản có Sửa hồ sơ và Đổi mật khẩu', (tester, config) async {
      await pumpScreen(tester, const HomePage(initialTab: 3), config: config);
      expect(find.text('Sửa hồ sơ'), findsOneWidget);
      expect(find.text('Đổi mật khẩu'), findsOneWidget);
      await tester.tap(find.text('Trần Minh Anh'));
      await pumpFrames(tester);
      expect(find.widgetWithText(AppBar, 'Sửa hồ sơ'), findsOneWidget);
    });
  });

  group('Màn chat', () {
    Future<TestApp> pumpChat(WidgetTester tester, ScreenConfig config,
        {FakeBackend? backend, int id = 10, bool connected = true}) {
      final fake = backend ?? FakeBackend();
      final conv = fake.mode == FakeMode.normal
          ? fake.conversation(id)
          : Conversation.fromJson({
              'id': id,
              'type': 'DIRECT',
              'members': [
                {'userId': 1, 'username': 'minhanh', 'displayName': 'Trần Minh Anh'},
                {'userId': 2, 'username': 'an.nguyen', 'displayName': 'Nguyễn Văn An'},
              ],
            });
      return pumpScreen(tester, ChatPage(conversation: conv),
          config: config, backend: fake, connected: connected);
    }

    screenTest('hội thoại 1-1', (tester, config) async {
      await pumpChat(tester, config);
      expect(find.text('Nguyễn Văn An'), findsWidgets);
      expect(find.text('Đang hoạt động'), findsOneWidget);
      expect(find.text('Đã xem'), findsOneWidget);
      if (config.textScale == 1) expect(find.textContaining('Hôm nay'), findsWidgets);
      expect(find.text('Nhắn tin…'), findsOneWidget);
    });

    screenTest('nhóm, có người soạn tin, mất kết nối', (tester, config) async {
      final app = await pumpChat(tester, config, id: 11, connected: false);
      app.realtime.debugEmit(TypingEvent(conversationId: 11, senderId: 3, typing: true));
      await pumpFrames(tester, frames: 2);
      expect(find.text('Nhóm đồ án Mobile'), findsOneWidget);
      expect(find.text('Đang kết nối lại…'), findsOneWidget);
      expect(find.byType(TypingBubble), findsOneWidget);
      expect(find.text('Lê Hoàng Cường'), findsOneWidget, reason: 'sender name above the first bubble of a run');
    });

    screenTest('chưa có tin nhắn', (tester, config) async {
      await pumpChat(tester, config, backend: FakeBackend(mode: FakeMode.empty));
      expect(find.text('Chưa có tin nhắn'), findsOneWidget);
    });

    screenTest('lỗi tải tin', (tester, config) async {
      await pumpChat(tester, config, backend: FakeBackend(mode: FakeMode.error));
      expect(find.text('Không tải được tin nhắn'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });

    screenTest('composer nhiều dòng', (tester, config) async {
      await pumpChat(tester, config);
      await tester.enterText(find.byType(TextField), List.filled(8, 'Một dòng tin nhắn khá dài').join('\n'));
      await tester.pump();
      expect(find.byTooltip('Gửi'), findsOneWidget);
    });

    testWidgets('chạm bong bóng để hiện giờ', (tester) async {
      await pumpChat(tester, screenConfigs[1]);
      expect(find.text('Phần màn chat tới đâu rồi?'), findsOneWidget);
      // "14:05", or "14:05 · 01/12/2026" when the message is from another day
      // (the fixtures are relative to now, e.g. just after midnight).
      final times = find.textContaining(RegExp(r'^\d\d:\d\d( · \d\d/\d\d/\d{4})?$'));
      final before = times.evaluate().length;
      await tester.tap(find.text('Phần màn chat tới đâu rồi?'));
      await tester.pump();
      expect(times.evaluate().length, before + 1);
    });

    testWidgets('nút gửi chỉ bật khi có chữ', (tester) async {
      await pumpChat(tester, screenConfigs[0]);
      final send = find.byTooltip('Gửi');
      bool enabled() => tester.widget<Semantics>(
            find.ancestor(of: send, matching: find.byType(Semantics)).first,
          ).properties.enabled ?? false;
      expect(enabled(), isFalse);
      await tester.enterText(find.byType(TextField), 'chào');
      await tester.pump();
      expect(enabled(), isTrue);
    });
  });
}
