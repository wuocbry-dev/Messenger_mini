import 'dart:async';

import '../../core/api_client.dart';
import '../../core/app_lifecycle.dart';
import '../../core/realtime.dart';
import '../call/call_controller.dart';
import '../chat/chat_store.dart';

/// Catches the signed-in session up when the app comes back to the
/// foreground: a fresh token, the STOMP connection, the conversation list
/// and any call ringing for me or running in my chats (`GET /calls/active`).
///
/// When the socket had dropped, reconnecting already reloads the lists and
/// calls (`onConnected`), so they are only fetched here when it is still up.
class ForegroundSync {
  ForegroundSync({
    required this.lifecycle,
    required this.api,
    required this.realtime,
    required this.store,
    required this.calls,
  }) {
    _sub = lifecycle.resumed.listen((_) => onResumed());
  }

  final AppLifecycle lifecycle;
  final ApiClient api;
  final RealtimeService realtime;
  final ChatStore store;
  final CallController calls;
  late final StreamSubscription<void> _sub;

  Future<void> onResumed() async {
    try {
      await api.ensureFreshToken();
    } catch (_) {
      // Offline: the reconnect below keeps retrying, and REST refreshes on 401.
    }
    if (realtime.resume()) return;
    await Future.wait([store.loadConversations(), calls.refreshActive()]);
  }

  void dispose() => _sub.cancel();
}
