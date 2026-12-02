import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/app_lifecycle.dart';
import 'core/realtime.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_pages.dart';
import 'features/call/call_api.dart';
import 'features/call/call_controller.dart';
import 'features/call/call_device.dart';
import 'features/call/call_keep_alive.dart';
import 'features/call/call_media.dart';
import 'features/call/call_screens.dart';
import 'features/chat/chat_store.dart';
import 'features/file/media_repository.dart';
import 'features/file/upload_service.dart';
import 'features/home/home_page.dart';
import 'features/home/session_scope.dart';
import 'features/notification/local_notifier.dart';
import 'features/notification/notification_settings.dart';
import 'features/user/image_source_picker.dart';
import 'shared/ui/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  DeviceImagePicker.useSystemPhotoPicker();
  // Draw behind the status and navigation bars on every Android version
  // (Android 15 forces it; older ones, like Android 9, would otherwise show
  // an opaque bar under the transparent style set in the app builder).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final theme = await ThemeController.load();
  final notificationSettings = await NotificationSettings.load();
  final notifier = DeviceNotifier();
  await notifier.init();
  final lifecycle = AppLifecycle()..observe();
  final api = ApiClient();
  final realtime = RealtimeService(api);
  final auth = AuthController(api, realtime);
  final calls = CallController(api: CallApi(api), realtime: realtime, media: AgoraCallMedia(), ringer: NativeRinger());
  // Calls follow the session: listen after sign-in, hang up on sign-out.
  void syncCalls() {
    final me = auth.me;
    if (auth.status == AuthStatus.signedIn && me != null) {
      calls.attach(me.id);
    } else if (auth.status == AuthStatus.signedOut) {
      calls.detach();
    }
  }

  auth.addListener(syncCalls);
  // Foreground service + screen kept on while a call is in progress.
  CallKeepAliveSync(calls, NativeCallKeepAlive());
  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: api),
        Provider.value(value: realtime),
        Provider.value(value: UploadService(api)),
        ChangeNotifierProvider(create: (_) => MediaRepository(api)),
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: lifecycle),
        ChangeNotifierProvider.value(value: notificationSettings),
        Provider<AppNotifier>.value(value: notifier),
        ChangeNotifierProvider.value(value: auth..init()),
        Provider<CallApi>.value(value: calls.api),
        Provider<CallMedia>.value(value: calls.media),
        Provider<CallPermissions>.value(value: DeviceCallPermissions()),
        ChangeNotifierProvider.value(value: calls),
      ],
      child: const MessengerMiniApp(),
    ),
  );
}

class MessengerMiniApp extends StatefulWidget {
  const MessengerMiniApp({super.key});

  @override
  State<MessengerMiniApp> createState() => _MessengerMiniAppState();
}

class _MessengerMiniAppState extends State<MessengerMiniApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Messenger Mini',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: context.watch<ThemeController>().mode,
      scaffoldMessengerKey: _messenger,
      // Calls sit above the Navigator so they survive moving between screens.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemBars(Theme.of(context).brightness),
        child: CallOverlay(messengerKey: _messenger, child: child!),
      ),
      home: const AuthGate(),
    );
  }
}

/// Shows login, home or a startup screen depending on the session.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    switch (auth.status) {
      case AuthStatus.loading:
        return const SplashScreen();
      case AuthStatus.offline:
        return Scaffold(
          body: SafeArea(
            child: ErrorState(
              title: 'Không kết nối được máy chủ',
              message: 'Kiểm tra mạng hoặc máy chủ rồi thử lại. Phiên đăng nhập của bạn vẫn được giữ.',
              onRetry: auth.init,
            ),
          ),
        );
      case AuthStatus.signedOut:
        return const LoginPage();
      case AuthStatus.signedIn:
        final me = auth.me!;
        // A fresh store per signed-in user; disposed on sign-out.
        return ChangeNotifierProvider(
          key: ValueKey(me.id),
          create: (ctx) => ChatStore(
            api: ctx.read<ApiClient>(),
            realtime: ctx.read<RealtimeService>(),
            meId: me.id,
          ),
          // Lets the call screens (above the Navigator) open the people picker.
          child: const CallChatLink(child: SessionScope(child: HomePage())),
        );
    }
  }
}

/// Logo in the middle while the saved session is restored.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 88),
            const SizedBox(height: AppSpacing.lg),
            Text('Messenger Mini', style: AppText.title.copyWith(color: c.textPrimary)),
            const SizedBox(height: AppSpacing.xl),
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
            ),
          ],
        ),
      ),
    );
  }
}
