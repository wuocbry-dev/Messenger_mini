import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/errors.dart';

/// Signed-in chat state shared by the tabs: conversations with their last
/// message, the user directory, presence, and who is typing where.
class ChatStore extends ChangeNotifier {
  ChatStore({required this.api, required this.realtime, required this.meId}) {
    _subs = [
      realtime.messages.listen(_onMessage),
      realtime.receipts.listen(_onReceipt),
      realtime.presence.listen(_onPresence),
      realtime.typing.listen(_onTyping),
      realtime.onConnected.listen((_) => refreshAll()),
    ];
    refreshAll();
  }

  final ApiClient api;
  final RealtimeService realtime;
  final int meId;
  late final List<StreamSubscription<dynamic>> _subs;

  List<Conversation> conversations = [];
  bool loadingConversations = false;
  String? conversationsError;

  List<UserSummary> users = [];
  bool loadingUsers = false;
  String? usersError;

  /// Conversation currently open on screen; its messages are marked READ by
  /// the chat page instead of DELIVERED here.
  int? activeConversationId;

  final Map<int, PresenceEvent> _presence = {};
  final Map<int, Map<int, Timer>> _typing = {};
  bool _disposed = false;

  Future<void> refreshAll() => Future.wait([loadConversations(), loadUsers()]);

  Future<void> loadConversations() async {
    loadingConversations = conversations.isEmpty;
    conversationsError = null;
    _notify();
    try {
      final list = (await api.get('/api/v1/conversations') as List).cast<Map<String, dynamic>>();
      final loaded = await Future.wait(list.map(_loadConversation));
      loaded.sort((a, b) => b.sortTime.compareTo(a.sortTime));
      conversations = loaded;
    } on ApiException catch (e) {
      conversationsError = friendlyError(e);
    }
    loadingConversations = false;
    _notify();
  }

  /// The list endpoint has no members or last message, so fetch the detail
  /// and the newest message for each conversation (as the web client does).
  Future<Conversation> _loadConversation(Map<String, dynamic> item) async {
    final id = (item['id'] as num).toInt();
    Conversation conv;
    try {
      conv = Conversation.fromJson(await api.get('/api/v1/conversations/$id') as Map<String, dynamic>);
    } catch (_) {
      conv = Conversation.fromJson(item);
    }
    try {
      final page = await api.get('/api/v1/conversations/$id/messages?page=0&size=1') as Map<String, dynamic>;
      final msgs = page['messages'] as List;
      if (msgs.isNotEmpty) conv.lastMessage = ChatMessage.fromJson(msgs.first as Map<String, dynamic>);
    } catch (_) {}
    final live = conversationById(id)?.lastMessage;
    if (live != null && (conv.lastMessage == null || live.createdAt.isAfter(conv.lastMessage!.createdAt))) {
      conv.lastMessage = live;
    }
    return conv;
  }

  Future<void> loadUsers() async {
    loadingUsers = users.isEmpty;
    usersError = null;
    _notify();
    try {
      final list = (await api.get('/api/v1/users') as List).cast<Map<String, dynamic>>();
      users = list.map(UserSummary.fromJson).toList()
        ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
      for (final u in users) {
        _presence[u.id] = PresenceEvent(userId: u.id, online: u.online, lastSeenAt: u.lastSeenAt);
      }
    } on ApiException catch (e) {
      usersError = friendlyError(e);
    }
    loadingUsers = false;
    _notify();
  }

  Conversation? conversationById(int id) {
    for (final c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Opens (or creates) the 1-to-1 conversation with [userId].
  Future<Conversation> openDirect(int userId) async {
    final res = await api.post('/api/v1/conversations/direct', {'targetUserId': userId});
    final conv = Conversation.fromJson(res as Map<String, dynamic>);
    final existing = conversationById(conv.id);
    if (existing != null) return existing;
    conversations = [conv, ...conversations];
    _notify();
    return conv;
  }

  bool isOnline(int userId) => _presence[userId]?.online ?? false;
  DateTime? lastSeen(int userId) => _presence[userId]?.lastSeenAt;

  Set<int> typingIn(int conversationId) => _typing[conversationId]?.keys.toSet() ?? const {};

  DateTime? _lastAvatarRefresh;

  /// A presigned avatar URL failed (most likely expired): reload users and
  /// conversations for fresh URLs, at most once a minute.
  void avatarFailed() {
    final now = DateTime.now();
    if (_lastAvatarRefresh != null && now.difference(_lastAvatarRefresh!) < const Duration(minutes: 1)) return;
    _lastAvatarRefresh = now;
    refreshAll();
  }

  /// Conversations whose newest message I have not read (tab badge).
  int get unreadCount => conversations.where(isUnread).length;

  /// Other people who are online now, by name.
  List<UserSummary> get onlineUsers => users.where((u) => isOnline(u.id)).toList();

  bool isUnread(Conversation c) {
    final m = c.lastMessage;
    return m != null && m.senderId != null && m.senderId != meId && !m.readBy(meId);
  }

  void _onMessage(ChatMessage msg) {
    final conv = conversationById(msg.conversationId);
    if (conv == null) {
      // Someone started a new conversation with us.
      loadConversations();
      return;
    }
    if (conv.lastMessage == null || !msg.createdAt.isBefore(conv.lastMessage!.createdAt)) {
      conv.lastMessage = msg;
    }
    _clearTyping(msg.conversationId, msg.senderId);
    conversations.sort((a, b) => b.sortTime.compareTo(a.sortTime));
    if (msg.senderId != meId && activeConversationId != msg.conversationId) {
      realtime.markReceipt(msg.id, read: false);
    }
    _notify();
  }

  void _onReceipt(ReceiptEvent e) {
    final last = conversationById(e.conversationId)?.lastMessage;
    if (last != null && last.id == e.messageId) {
      last.applyReceipt(e);
      _notify();
    }
  }

  void _onPresence(PresenceEvent e) {
    _presence[e.userId] = e;
    _notify();
  }

  void _onTyping(TypingEvent e) {
    final timers = _typing.putIfAbsent(e.conversationId, () => {});
    timers.remove(e.senderId)?.cancel();
    if (e.typing) {
      // Clear on our own if the "stopped typing" event never arrives.
      timers[e.senderId] = Timer(const Duration(seconds: 6), () => _clearTyping(e.conversationId, e.senderId));
    }
    _notify();
  }

  void _clearTyping(int conversationId, int? senderId) {
    final removed = _typing[conversationId]?.remove(senderId);
    if (removed != null) {
      removed.cancel();
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
    for (final timers in _typing.values) {
      for (final t in timers.values) {
        t.cancel();
      }
    }
    super.dispose();
  }
}
