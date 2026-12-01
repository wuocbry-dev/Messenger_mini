import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/realtime.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_pages.dart';
import 'features/chat/chat_store.dart';
import 'features/home/home_page.dart';
import 'shared/widgets.dart';

void main() {
  final api = ApiClient();
  final realtime = RealtimeService(api);
  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: api),
        Provider.value(value: realtime),
        ChangeNotifierProvider(create: (_) => AuthController(api, realtime)..init()),
      ],
      child: const MessengerMiniApp(),
    ),
  );
}

class MessengerMiniApp extends StatelessWidget {
  const MessengerMiniApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
          // Fidelity keeps the primary close to the brand blue instead of a muted tone.
          colorScheme: ColorScheme.fromSeed(
            seedColor: kBrandColor,
            brightness: b,
            dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
          ),
          useMaterial3: true,
          inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        );
    return MaterialApp(
      title: 'Messenger Mini',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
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
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.offline:
        return Scaffold(
          body: InfoState(
            icon: Icons.cloud_off,
            text: auth.offlineMessage ?? 'Không kết nối được máy chủ.',
            onRetry: auth.init,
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
          child: const HomePage(),
        );
    }
  }
}
