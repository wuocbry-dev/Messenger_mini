import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import 'api_client.dart';
import 'config.dart';
import 'models.dart';

/// STOMP-over-WebSocket connection to `/ws`, with the same destinations as
/// the web client. Reconnects itself and refreshes the JWT before each CONNECT.
class RealtimeService {
  RealtimeService(this._api);

  final ApiClient _api;
  StompClient? _client;
  Timer? _retryTimer;
  bool _wanted = false;

  final ValueNotifier<bool> connected = ValueNotifier(false);

  final _messages = StreamController<ChatMessage>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _receipts = StreamController<ReceiptEvent>.broadcast();
  final _presence = StreamController<PresenceEvent>.broadcast();
  final _calls = StreamController<CallInfo>.broadcast();
  final _reconnected = StreamController<void>.broadcast();

  Stream<ChatMessage> get messages => _messages.stream;
  Stream<TypingEvent> get typing => _typing.stream;
  Stream<ReceiptEvent> get receipts => _receipts.stream;
  Stream<PresenceEvent> get presence => _presence.stream;

  /// `CallEvent`s from `/user/queue/calls`.
  Stream<CallInfo> get calls => _calls.stream;

  /// Fires after every successful (re)connect so screens can reload anything
  /// they may have missed while offline.
  Stream<void> get onConnected => _reconnected.stream;

  void connect() {
    _wanted = true;
    _open();
  }

  void disconnect() {
    _wanted = false;
    _retryTimer?.cancel();
    _client?.deactivate();
    _client = null;
    connected.value = false;
  }

  /// Back from the background: Android may have dropped the socket without
  /// telling us yet, so when not connected, retry now instead of waiting for
  /// the retry timer. Returns true when a new connection was started (its
  /// [onConnected] will then fire); false when already connected or not wanted.
  bool resume() {
    if (!_wanted || connected.value) return false;
    _retryTimer?.cancel();
    final stale = _client;
    _client = null;
    stale?.deactivate();
    _open();
    return true;
  }

  bool _opening = false;

  Future<void> _open() async {
    if (!_wanted || _client != null || _opening) return;
    _opening = true;
    try {
      await _api.ensureFreshToken();
    } finally {
      _opening = false;
    }
    final token = _api.accessToken;
    if (!_wanted || token == null || _client != null) return;

    late final StompClient client;
    client = StompClient(
      config: StompConfig(
        url: AppConfig.wsUrl,
        stompConnectHeaders: {'Authorization': 'Bearer $token'},
        // Reconnects are handled here so each attempt gets a fresh token.
        reconnectDelay: Duration.zero,
        heartbeatIncoming: const Duration(seconds: 10),
        heartbeatOutgoing: const Duration(seconds: 10),
        connectionTimeout: const Duration(seconds: 10),
        onConnect: (_) => _onConnect(client),
        onStompError: (_) => _dropAndRetry(client),
        onWebSocketError: (_) => _dropAndRetry(client),
        onWebSocketDone: () => _dropAndRetry(client),
      ),
    );
    _client = client;
    client.activate();
  }

  void _onConnect(StompClient client) {
    if (!identical(client, _client)) return;
    void sub<T>(String dest, StreamController<T> out, T Function(Map<String, dynamic>) parse) {
      client.subscribe(
        destination: dest,
        callback: (frame) {
          final body = frame.body;
          if (body == null || body.isEmpty) return;
          try {
            out.add(parse(jsonDecode(body) as Map<String, dynamic>));
          } catch (e) {
            debugPrint('Bad payload on $dest: $e');
          }
        },
      );
    }

    sub('/user/queue/messages', _messages, ChatMessage.fromJson);
    sub('/user/queue/typing', _typing, TypingEvent.fromJson);
    sub('/user/queue/receipts', _receipts, ReceiptEvent.fromJson);
    sub('/user/queue/presence', _presence, PresenceEvent.fromJson);
    sub('/user/queue/calls', _calls, CallInfo.fromJson);
    connected.value = true;
    _reconnected.add(null);
  }

  void _dropAndRetry(StompClient client) {
    // Ignore late callbacks from a client that was already replaced.
    if (!identical(client, _client)) return;
    connected.value = false;
    _client = null;
    client.deactivate();
    if (!_wanted) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 3), _open);
  }

  bool _publish(String destination, Map<String, dynamic> body) {
    final client = _client;
    if (client == null || !client.connected) return false;
    client.send(destination: destination, body: jsonEncode(body));
    return true;
  }

  /// Feeds an event into the streams as if it came from the server.
  /// Used by widget and screenshot tests.
  @visibleForTesting
  void debugEmit(Object event) {
    switch (event) {
      case ChatMessage m:
        _messages.add(m);
      case TypingEvent t:
        _typing.add(t);
      case ReceiptEvent r:
        _receipts.add(r);
      case PresenceEvent p:
        _presence.add(p);
      case CallInfo c:
        _calls.add(c);
    }
  }

  /// Returns false when offline so the caller can fall back to REST.
  bool sendText(int conversationId, String content) => _publish(
      '/app/chat.send', {'conversationId': conversationId, 'type': 'TEXT', 'content': content});

  void sendTyping(int conversationId, bool typing) =>
      _publish('/app/typing', {'conversationId': conversationId, 'typing': typing});

  void markReceipt(int messageId, {required bool read}) =>
      _publish('/app/receipts.mark', {'messageId': messageId, 'state': read ? 'READ' : 'DELIVERED'});
}
