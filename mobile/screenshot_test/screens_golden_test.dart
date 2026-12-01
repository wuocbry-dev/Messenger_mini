// Screenshots for self-review (UI-GUIDE §7.2). Not part of `flutter test`.
//
//   flutter test screenshot_test --update-goldens
//
// PNGs land in screenshot_test/goldens/ (git-ignored). Open each one and
// check margins, spacing, clipped text, colors and dark mode.
@Tags(['screenshot'])
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart' show Conversation;
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/auth/auth_pages.dart';
import 'package:messenger_mini/features/chat/chat_page.dart';
import 'package:messenger_mini/features/home/home_page.dart';
import 'package:messenger_mini/main.dart';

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
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
  });

  shot('31_settings_theme_sheet', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
    await tester.tap(find.text('Giao diện'));
    await pumpFrames(tester);
  });

  shot('32_settings_logout_dialog', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
    await tester.tap(find.text('Đăng xuất'));
    await pumpFrames(tester);
  });

  shot('33_settings_rename_dialog', (tester, config) async {
    await pumpScreen(tester, const HomePage(initialTab: 2), config: config);
    await tester.tap(find.text('Trần Minh Anh'));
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
