import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/app_lifecycle.dart';
import '../../core/realtime.dart';
import '../call/call_controller.dart';
import '../chat/chat_store.dart';
import '../notification/local_notifier.dart';
import '../notification/notification_center.dart';
import '../notification/notification_settings.dart';
import 'foreground_sync.dart';
import 'home_page.dart';

/// Wraps the signed-in shell with what follows the app in and out of the
/// background: catching up on resume ([ForegroundSync]), local
/// notifications ([NotificationCenter]) and where a tapped notification
/// leads. Also asks once for the notification permission (Android 13+).
class SessionScope extends StatefulWidget {
  const SessionScope({super.key, required this.child});

  final Widget child;

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope> {
  ForegroundSync? _sync;
  NotificationCenter? _center;
  StreamSubscription<NotificationTap>? _taps;

  @override
  void initState() {
    super.initState();
    final lifecycle = context.read<AppLifecycle>();
    final store = context.read<ChatStore>();
    final calls = context.read<CallController>();
    final realtime = context.read<RealtimeService>();
    final notifier = context.read<AppNotifier>();
    final settings = context.read<NotificationSettings>();
    _sync = ForegroundSync(
      lifecycle: lifecycle,
      api: context.read<ApiClient>(),
      realtime: realtime,
      store: store,
      calls: calls,
    );
    _center = NotificationCenter(
      notifier: notifier,
      settings: settings,
      lifecycle: lifecycle,
      realtime: realtime,
      store: store,
      calls: calls,
    );
    _taps = notifier.taps.listen(_onTap);
    unawaited(_askPermissionOnce(notifier, settings));
  }

  Future<void> _askPermissionOnce(AppNotifier notifier, NotificationSettings settings) async {
    if (settings.asked || !settings.enabled) return;
    await settings.markAsked();
    final allowed = await notifier.requestPermission();
    if (!allowed) await settings.setEnabled(false);
  }

  Future<void> _onTap(NotificationTap tap) async {
    final calls = context.read<CallController>();
    switch (tap) {
      case CallTap(:final callId, answer: true):
        calls.requestAnswer(callId);
      case CallTap(:final callId, answer: false):
        await calls.declineFromNotification(callId);
      case CallTap():
        break; // The app is open; the incoming-call screen shows the call.
      case OpenConversationTap(:final conversationId):
        await _openConversation(conversationId);
    }
  }

  Future<void> _openConversation(int id) async {
    final store = context.read<ChatStore>();
    if (store.activeConversationId == id) return;
    var conv = store.conversationById(id);
    if (conv == null) {
      try {
        conv = await store.refreshConversation(id);
      } catch (_) {
        return; // No longer a member, or offline: stay on the list.
      }
    }
    if (!mounted) return;
    final calls = context.read<CallController>();
    if (calls.active != null && !calls.active!.minimized) calls.minimize();
    Navigator.of(context).popUntil((route) => route.isFirst);
    openChat(context, conv);
  }

  @override
  void dispose() {
    _taps?.cancel();
    _center?.dispose();
    _sync?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
