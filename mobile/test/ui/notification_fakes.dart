import 'dart:async';

import 'package:messenger_mini/features/call/call_keep_alive.dart';
import 'package:messenger_mini/features/notification/local_notifier.dart';

/// Records what the app would show in the notification shade.
class FakeNotifier implements AppNotifier {
  FakeNotifier({this.permission = true});

  /// Answer to the next permission prompt.
  bool permission;
  int permissionRequests = 0;

  /// Shown now: conversation id -> (title, body).
  final messages = <int, (String, String)>{};

  /// Every message notification posted, in order.
  final posted = <(int, String, String)>[];

  /// Shown now: call id -> (title, body).
  final calls = <int, (String, String)>{};

  final _taps = StreamController<NotificationTap>.broadcast();

  /// Simulates tapping a notification (or one of its buttons).
  void tap(NotificationTap tap) => _taps.add(tap);

  @override
  Future<void> init() async {}

  @override
  Stream<NotificationTap> get taps => _taps.stream;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> showMessage({required int conversationId, required String title, required String body}) async {
    messages[conversationId] = (title, body);
    posted.add((conversationId, title, body));
  }

  @override
  Future<void> cancelMessages(Iterable<int> conversationIds) async {
    for (final id in conversationIds) {
      messages.remove(id);
    }
  }

  @override
  Future<void> showIncomingCall({required int callId, required String title, required String body}) async {
    calls[callId] = (title, body);
  }

  @override
  Future<void> cancelCall(int callId) async => calls.remove(callId);
}

/// Records the in-call service and keep-screen-on requests.
class FakeCallKeepAlive implements CallKeepAlive {
  final log = <String>[];
  bool running = false;
  bool screenOn = false;
  String? title;
  bool camera = false;

  @override
  Future<void> start({required String title, required bool camera}) async {
    running = true;
    this.title = title;
    this.camera = camera;
    log.add('start $title camera=$camera');
  }

  @override
  Future<void> stop() async {
    running = false;
    log.add('stop');
  }

  @override
  Future<void> keepScreenOn(bool on) async {
    screenOn = on;
    log.add('screen $on');
  }
}
