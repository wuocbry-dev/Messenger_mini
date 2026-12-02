import 'dart:async';

import '../../core/app_lifecycle.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';
import '../call/call_controller.dart';
import '../chat/chat_store.dart';
import '../chat/chat_text.dart';
import 'local_notifier.dart';
import 'notification_settings.dart';

/// Decides when to post local notifications for the signed-in user.
///
/// Only while the app is in the background and the "Thông báo" switch is on:
/// - a message from someone else: title = conversation name, body = the same
///   preview as the chat list, one notification per conversation (the newest
///   replaces the previous one);
/// - a call ringing for me: a high-priority notification with "Nghe" /
///   "Từ chối", removed as soon as it stops ringing.
///
/// Coming back to the foreground clears the message notifications (the app
/// is on screen) and the call one (the incoming-call screen takes over).
class NotificationCenter {
  NotificationCenter({
    required this.notifier,
    required this.settings,
    required this.lifecycle,
    required this.realtime,
    required this.store,
    required this.calls,
  }) {
    _sub = realtime.messages.listen(_onMessage);
    lifecycle.addListener(_onLifecycle);
    settings.addListener(_syncCall);
    calls.addListener(_syncCall);
    _syncCall();
  }

  final AppNotifier notifier;
  final NotificationSettings settings;
  final AppLifecycle lifecycle;
  final RealtimeService realtime;
  final ChatStore store;
  final CallController calls;

  late final StreamSubscription<ChatMessage> _sub;
  final Set<int> _shownConversations = {};
  int? _shownCall;
  bool _disposed = false;

  int get _meId => store.meId;
  bool get _allowed => settings.enabled && !lifecycle.foreground;

  Future<void> _onMessage(ChatMessage msg) async {
    if (!_allowed || msg.senderId == null || msg.senderId == _meId || msg.type == 'SYSTEM') return;
    var conv = store.conversationById(msg.conversationId);
    if (conv == null) {
      try {
        conv = await store.refreshConversation(msg.conversationId);
      } catch (_) {
        conv = null;
      }
    }
    if (_disposed || !_allowed) return;
    final title = conv?.displayTitle(_meId) ?? (msg.senderDisplayName.isEmpty ? 'Tin nhắn mới' : msg.senderDisplayName);
    final body = conv == null ? msg.preview : messagePreview(msg, conv, _meId);
    _shownConversations.add(msg.conversationId);
    await notifier.showMessage(conversationId: msg.conversationId, title: title, body: body);
  }

  void _onLifecycle() {
    if (lifecycle.foreground && _shownConversations.isNotEmpty) {
      final ids = _shownConversations.toList();
      _shownConversations.clear();
      unawaited(notifier.cancelMessages(ids));
    }
    _syncCall();
  }

  /// Keeps the call notification in step with the ringing call.
  void _syncCall() {
    if (_disposed) return;
    final ringing = _allowed ? calls.incoming : null;
    if (ringing?.callId == _shownCall) return;
    final previous = _shownCall;
    _shownCall = ringing?.callId;
    if (previous != null) unawaited(notifier.cancelCall(previous));
    if (ringing != null) {
      final (title, body) = incomingCallText(ringing, _meId, store.conversationById(ringing.conversationId));
      unawaited(notifier.showIncomingCall(callId: ringing.callId, title: title, body: body));
    }
  }

  void dispose() {
    _disposed = true;
    _sub.cancel();
    lifecycle.removeListener(_onLifecycle);
    settings.removeListener(_syncCall);
    calls.removeListener(_syncCall);
    final call = _shownCall;
    if (call != null) unawaited(notifier.cancelCall(call));
    if (_shownConversations.isNotEmpty) unawaited(notifier.cancelMessages(_shownConversations.toList()));
  }
}

/// Title and body of the incoming-call notification: who is calling, and
/// what kind of call (with the group's name for group calls).
(String, String) incomingCallText(CallInfo call, int meId, Conversation? conversation) {
  final caller = call.participant(call.actorId ?? call.callerId) ?? call.participant(call.callerId);
  final name = caller?.displayName ?? 'Ai đó';
  final kind = call.video ? 'video' : 'thoại';
  if (call.isGroup || (conversation?.isGroup ?? false)) {
    final group = conversation?.displayTitle(meId);
    return (name, group == null ? 'Cuộc gọi nhóm $kind' : 'Cuộc gọi nhóm $kind · $group');
  }
  return (name, 'Cuộc gọi $kind đến');
}
