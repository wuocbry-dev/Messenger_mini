import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/shared/ui/ui.dart';

/// Pumps a single component on a themed page.
Future<void> pumpComponent(WidgetTester tester, Widget child, {bool dark = false}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Scaffold(body: Center(child: child)),
  ));
}

void main() {
  group('AppAvatar', () {
    test('initials use the first and last word', () {
      expect(AppAvatar.initials('Nguyễn Văn An'), 'NA');
      expect(AppAvatar.initials('an'), 'A');
      expect(AppAvatar.initials('  '), '?');
      expect(AppAvatar.initials('Ánh'), 'Á');
    });

    test('color index is stable and within the palette', () {
      expect(AppAvatar.colorIndex('Nguyễn Văn An', 8), AppAvatar.colorIndex('nguyễn văn an ', 8));
      for (final n in ['a', 'Bình', 'Cường', '']) {
        expect(AppAvatar.colorIndex(n, 8), inInclusiveRange(0, 7));
      }
    });

    testWidgets('shows initials and an online dot', (tester) async {
      await pumpComponent(tester, const AppAvatar(name: 'Trần Bình', online: true, size: 56));
      expect(find.text('TB'), findsOneWidget);
      expect(find.bySemanticsLabel('Trần Bình, đang hoạt động'), findsOneWidget);
    });

    testWidgets('group avatar draws two members', (tester) async {
      await pumpComponent(tester, const AppGroupAvatar(names: ['An', 'Bình']));
      expect(find.text('A'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
    });
  });

  group('AppButton', () {
    testWidgets('loading shows a spinner and blocks taps', (tester) async {
      var taps = 0;
      await pumpComponent(tester, AppButton(label: 'Lưu', loading: true, onPressed: () => taps++));
      expect(find.text('Lưu'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('variants are tappable and 48 tall', (tester) async {
      var taps = 0;
      for (final b in [
        AppButton(label: 'A', onPressed: () => taps++),
        AppButton.secondary(label: 'B', onPressed: () => taps++),
        AppButton.text(label: 'C', onPressed: () => taps++),
        AppButton.danger(label: 'D', onPressed: () => taps++),
      ]) {
        await pumpComponent(tester, b);
        await tester.tap(find.byType(FilledButton));
        expect(tester.getSize(find.byType(FilledButton)).height, greaterThanOrEqualTo(48));
      }
      expect(taps, 4);
    });

    testWidgets('icon button has a tooltip and a 48dp target', (tester) async {
      await pumpComponent(tester, AppIconButton(icon: Icons.add, tooltip: 'Thêm', onPressed: () {}));
      expect(find.byTooltip('Thêm'), findsOneWidget);
      expect(tester.getSize(find.byType(IconButton)).width, greaterThanOrEqualTo(48));
    });
  });

  group('Text fields', () {
    testWidgets('password field toggles visibility', (tester) async {
      await pumpComponent(tester, const SizedBox(width: 300, child: AppTextField(hint: 'Mật khẩu', password: true)));
      TextField field() => tester.widget<TextField>(find.byType(TextField));
      expect(field().obscureText, isTrue);
      await tester.tap(find.byTooltip('Hiện mật khẩu'));
      await tester.pump();
      expect(field().obscureText, isFalse);
      expect(find.byTooltip('Ẩn mật khẩu'), findsOneWidget);
    });

    testWidgets('search field clears its text', (tester) async {
      final changes = <String>[];
      await pumpComponent(tester, SizedBox(width: 300, child: AppSearchField(onChanged: changes.add)));
      expect(find.byTooltip('Xóa tìm kiếm'), findsNothing);
      await tester.enterText(find.byType(TextField), 'an');
      await tester.pump();
      await tester.tap(find.byTooltip('Xóa tìm kiếm'));
      await tester.pump();
      expect(changes, ['an', '']);
      expect(find.text('an'), findsNothing);
    });
  });

  group('Badges and headers', () {
    testWidgets('unread badge caps at 99+', (tester) async {
      await pumpComponent(tester, const UnreadBadge(count: 150));
      expect(find.text('99+'), findsOneWidget);
      await pumpComponent(tester, const UnreadBadge(count: 7));
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('section header is upper case', (tester) async {
      await pumpComponent(tester, const SectionHeader('Ứng dụng'));
      expect(find.text('ỨNG DỤNG'), findsOneWidget);
    });
  });

  group('States', () {
    testWidgets('empty state runs its action', (tester) async {
      var tapped = false;
      await pumpComponent(
        tester,
        EmptyState(icon: Icons.chat, title: 'Trống', message: 'Mô tả', actionLabel: 'Làm gì đó', onAction: () => tapped = true),
      );
      await tester.tap(find.text('Làm gì đó'));
      expect(tapped, isTrue);
    });

    testWidgets('error state has a retry button', (tester) async {
      var retried = 0;
      await pumpComponent(tester, ErrorState(message: 'Lỗi mạng', onRetry: () => retried++));
      await tester.tap(find.text('Thử lại'));
      expect(retried, 1);
    });

    testWidgets('skeleton list shows placeholder rows', (tester) async {
      await pumpComponent(tester, const SizedBox(height: 400, child: SkeletonList(count: 3)));
      expect(find.bySemanticsLabel('Đang tải'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('connection banner slides in and out', (tester) async {
      final connected = ValueNotifier(true);
      await pumpComponent(tester, ConnectionBanner(connected: connected));
      expect(find.text('Đang kết nối lại…'), findsNothing);
      connected.value = false;
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Đang kết nối lại…'), findsOneWidget);
      connected.value = true;
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Đang kết nối lại…'), findsNothing);
    });
  });

  group('Overlays', () {
    Future<BuildContext> host(WidgetTester tester) async {
      late BuildContext ctx;
      await pumpComponent(tester, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }));
      return ctx;
    }

    testWidgets('confirm dialog resolves true / false', (tester) async {
      final ctx = await host(tester);
      final result = ConfirmDialog.show(ctx, title: 'Xóa?', confirmLabel: 'Xóa', danger: true);
      await tester.pumpAndSettle();
      expect(find.text('Xóa?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);

      final cancelled = ConfirmDialog.show(ctx, title: 'Xóa?', confirmLabel: 'Xóa');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(await cancelled, isFalse);
    });

    testWidgets('bottom sheet runs the chosen action', (tester) async {
      final ctx = await host(tester);
      var chosen = '';
      AppBottomSheet.show(ctx, title: 'Chọn', actions: [
        AppSheetAction(icon: Icons.light_mode, label: 'Sáng', onTap: () => chosen = 'light'),
        AppSheetAction(icon: Icons.dark_mode, label: 'Tối', selected: true, onTap: () => chosen = 'dark'),
      ]);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Sáng'));
      await tester.pumpAndSettle();
      expect(chosen, 'light');
      expect(find.text('Chọn'), findsNothing);
    });

    testWidgets('snack shows a Vietnamese message for API errors', (tester) async {
      final ctx = await host(tester);
      AppSnack.error(ctx, ApiException(401, 'Invalid username/email or password', code: 'INVALID_CREDENTIALS'));
      await tester.pump();
      expect(find.text('Sai tên đăng nhập hoặc mật khẩu.'), findsOneWidget);
    });
  });

  group('Tiles', () {
    testWidgets('conversation tile: unread dot, typing preview', (tester) async {
      await pumpComponent(
        tester,
        const SizedBox(
          width: 360,
          child: ConversationTile(
            avatar: AppAvatar(name: 'An', size: 56),
            title: 'An',
            preview: 'đang soạn tin…',
            time: '14:05',
            unread: true,
            typing: true,
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('An, có tin chưa đọc')), findsOneWidget);
      final preview = tester.widget<Text>(find.text('đang soạn tin…'));
      expect(preview.style?.fontStyle, FontStyle.italic);
    });

    testWidgets('user tile shows status in success color when online', (tester) async {
      await pumpComponent(
        tester,
        const SizedBox(
          width: 360,
          child: UserTile(avatar: AppAvatar(name: 'An'), name: 'An', status: 'Đang hoạt động', online: true),
        ),
      );
      final status = tester.widget<Text>(find.text('Đang hoạt động'));
      expect(status.style?.color, AppColors.light.success);
    });
  });

  test('theme exposes the color tokens in both modes', () {
    expect(AppTheme.light().extension<AppColors>()!.primary, const Color(0xFF5B5BD6));
    expect(AppTheme.dark().extension<AppColors>()!.primary, const Color(0xFF7C7CF0));
    expect(AppTheme.dark().scaffoldBackgroundColor, const Color(0xFF0F1117));
  });
}
