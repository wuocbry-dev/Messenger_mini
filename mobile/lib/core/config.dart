/// Runtime configuration, set at build time with `--dart-define`.
///
/// The Android emulator reaches the host machine's `localhost` through
/// `10.0.2.2`, so that is the default for local development:
///
/// ```
/// flutter run --dart-define=API_URL=https://chat.example.com
/// ```
class AppConfig {
  AppConfig._();

  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// Shown in Settings; keep in step with `version` in pubspec.yaml.
  static const String version = '1.0.0';

  /// Native WebSocket STOMP endpoint (`/ws`) on the same host as the API.
  static String get wsUrl {
    final uri = Uri.parse(apiUrl);
    return uri
        .replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws', path: '/ws')
        .toString();
  }
}
