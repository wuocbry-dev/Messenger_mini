import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/app_lifecycle.dart';
import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/core/realtime.dart';
import 'package:messenger_mini/features/auth/auth_controller.dart';
import 'package:messenger_mini/features/call/call_api.dart';
import 'package:messenger_mini/features/call/call_controller.dart';
import 'package:messenger_mini/features/call/call_device.dart';
import 'package:messenger_mini/features/call/call_media.dart';
import 'package:messenger_mini/features/call/call_screens.dart';
import 'package:messenger_mini/features/chat/chat_store.dart';
import 'package:messenger_mini/features/file/media_repository.dart';
import 'package:messenger_mini/features/file/upload_service.dart';
import 'package:messenger_mini/features/notification/local_notifier.dart';
import 'package:messenger_mini/features/notification/notification_settings.dart';
import 'package:messenger_mini/shared/theme/theme.dart';

import 'call_fakes.dart';
import 'fake_backend.dart';
import 'notification_fakes.dart';

export 'call_fakes.dart';
export 'fake_backend.dart';
export 'notification_fakes.dart';

/// One screen size / theme / text size combination (UI-GUIDE §7).
class ScreenConfig {
  const ScreenConfig(this.name, this.size, {this.dark = false, this.textScale = 1});

  final String name;
  final Size size;
  final bool dark;
  final double textScale;

  @override
  String toString() => name;
}

/// The three configurations every screen must survive without overflow.
const screenConfigs = [
  ScreenConfig('360x640 sáng', Size(360, 640)),
  ScreenConfig('411x891 tối', Size(411, 891), dark: true),
  ScreenConfig('360x640 chữ 130%', Size(360, 640), textScale: 1.3),
];

/// Everything a screen may read from the provider tree, wired to a [FakeBackend].
/// A 1×1 PNG for images in widget tests.
final kTinyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

/// Loads images from memory instead of the network: fixture photos when
/// they exist (screenshots), a tiny PNG otherwise. Odd file ids get the
/// portrait photo, even ones the landscape photo.
class TestMediaRepository extends MediaRepository {
  TestMediaRepository(super.api, {super.client, super.opener, super.directory});

  static final _landscape = _fixture('photo_landscape.png');
  static final _portrait = _fixture('photo_portrait.png');

  static List<int>? _fixture(String name) {
    final f = File('screenshot_test/fixtures/$name');
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  @override
  ImageProvider imageFor(String url) {
    final id = int.tryParse(RegExp(r'/files/(\d+)').firstMatch(url)?.group(1) ?? '') ?? 0;
    final bytes = (id.isOdd ? _portrait : _landscape) ?? kTinyPng;
    return MemoryImage(Uint8List.fromList(bytes));
  }
}

/// Records what the app asked to open in another app.
class RecordingOpener implements FileOpener {
  final opened = <String>[];

  @override
  Future<bool> open(String path, {String? mimeType}) async {
    opened.add(path);
    return true;
  }
}

class TestApp {
  TestApp._(this.backend, this.api, this.realtime, this.auth, this.theme);

  final FakeBackend backend;
  final ApiClient api;
  final RealtimeService realtime;
  final AuthController auth;
  final ThemeController theme;

  /// Created lazily by the provider when the screen needs it.
  ChatStore? store;

  late final TestMediaRepository media;
  final opener = RecordingOpener();

  final callMedia = FakeCallMedia();
  final ringer = FakeRinger();
  final permissions = FakeCallPermissions();
  late final CallController calls;

  final lifecycle = AppLifecycle();
  late final NotificationSettings notifications;
  late final FakeNotifier notifier;
}

/// Pumps [screen] inside the app's theme and providers at [config]'s size,
/// lets the fake backend answer, and returns the wiring for further checks.
///
/// - [signedIn]: whether `AuthController.me` is set (Settings, headers).
/// - [withStore]: provide a [ChatStore] (all signed-in screens).
/// - [connected]: realtime state, so the reconnect banner can be shown or hidden.
/// - [settle]: pump until the backend answered; false keeps the first frame
///   (loading skeletons).
Future<TestApp> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  ScreenConfig config = const ScreenConfig('411x891', Size(411, 891)),
  FakeBackend? backend,
  AuthStatus authStatus = AuthStatus.signedIn,
  bool withStore = true,
  bool connected = true,
  bool settle = true,
  AppUser? me,
  bool notificationsAsked = true,
  bool notificationPermission = true,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});

  tester.view.physicalSize = config.size * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);

  final fake = backend ?? FakeBackend();
  final api = ApiClient(client: fake.client);
  final realtime = RealtimeService(api)..connected.value = connected;
  final auth = AuthController(api, realtime)..status = authStatus;
  if (authStatus == AuthStatus.signedIn) auth.me = me ?? fakeMe;
  final theme = ThemeController(initial: config.dark ? ThemeMode.dark : ThemeMode.light);
  final app = TestApp._(fake, api, realtime, auth, theme)
    ..media = TestMediaRepository(api, client: fake.client, directory: () async => Directory.systemTemp);
  app.media.opener = app.opener;
  app
    ..notifications = NotificationSettings(asked: notificationsAsked)
    ..notifier = FakeNotifier(permission: notificationPermission);
  app.calls = CallController(api: CallApi(api), realtime: realtime, media: app.callMedia, ringer: app.ringer);
  addTearDown(app.calls.detach);
  if (authStatus == AuthStatus.signedIn) app.calls.attach((me ?? fakeMe).id);

  Widget child = screen;
  if (withStore) {
    child = ChangeNotifierProvider<ChatStore>(
      create: (_) => app.store = ChatStore(api: api, realtime: realtime, meId: fakeMe.id),
      child: CallChatLink(child: child),
    );
  }

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider.value(value: api),
        Provider.value(value: realtime),
        Provider.value(value: UploadService(api, client: fake.client)),
        ChangeNotifierProvider<MediaRepository>.value(value: app.media),
        Provider<CallApi>.value(value: app.calls.api),
        Provider<CallMedia>.value(value: app.callMedia),
        Provider<CallPermissions>.value(value: app.permissions),
        ChangeNotifierProvider<CallController>.value(value: app.calls),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: app.lifecycle),
        ChangeNotifierProvider.value(value: app.notifications),
        Provider<AppNotifier>.value(value: app.notifier),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: theme.mode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(config.textScale)),
          child: CallOverlay(child: child!),
        ),
        home: child,
      ),
    ),
  );
  if (settle) await pumpFrames(tester);
  // The call controller's catch-up request on sign-in is not part of what
  // screens do; keep the recorded requests about the screen under test.
  fake.requests.removeWhere((r) => r.url.path == '/api/v1/calls/active');
  return app;
}

/// Lets the fake backend's futures complete and short animations finish,
/// without waiting for endless ones (skeleton shimmer, typing dots).
Future<void> pumpFrames(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Registers one test per [screenConfigs] entry that pumps a screen and
/// fails on any layout overflow or other exception.
void screenTest(String description, Future<void> Function(WidgetTester tester, ScreenConfig config) body) {
  for (final config in screenConfigs) {
    testWidgets('$description · $config', (tester) async {
      await body(tester, config);
      expect(tester.takeException(), isNull);
    });
  }
}

/// Makes [senderId] appear to be typing in [conversationId].
void emitTyping(TestApp app, int conversationId, int senderId) =>
    app.realtime.debugEmit(TypingEvent(conversationId: conversationId, senderId: senderId, typing: true));

/// Feeds a realtime event (call event, message, ...) as if from the server.
void emitEvent(TestApp app, Object event) => app.realtime.debugEmit(event);
