import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../shared/theme/theme.dart';

/// What the person tapped on a notification.
sealed class NotificationTap {
  const NotificationTap();
}

/// A message notification: open that chat.
class OpenConversationTap extends NotificationTap {
  const OpenConversationTap(this.conversationId);
  final int conversationId;

  @override
  bool operator ==(Object other) => other is OpenConversationTap && other.conversationId == conversationId;
  @override
  int get hashCode => conversationId.hashCode;
}

/// The incoming-call notification: its body ([answer] null), "Nghe" or "Từ chối".
class CallTap extends NotificationTap {
  const CallTap(this.callId, {this.answer});
  final int callId;
  final bool? answer;

  @override
  bool operator ==(Object other) => other is CallTap && other.callId == callId && other.answer == answer;
  @override
  int get hashCode => Object.hash(callId, answer);
}

const kAnswerAction = 'answer';
const kDeclineAction = 'decline';

/// Payload stored on a notification so a tap can be routed back.
String conversationPayload(int conversationId) => 'conversation:$conversationId';
String callPayload(int callId) => 'call:$callId';

/// Turns a notification [payload] and the pressed [actionId] back into a tap.
NotificationTap? parseNotificationTap(String? payload, String? actionId) {
  final match = RegExp(r'^(conversation|call):(\d+)$').firstMatch(payload ?? '');
  if (match == null) return null;
  final id = int.parse(match.group(2)!);
  if (match.group(1) == 'conversation') return OpenConversationTap(id);
  return switch (actionId) {
    kAnswerAction => CallTap(id, answer: true),
    kDeclineAction => CallTap(id, answer: false),
    _ => CallTap(id),
  };
}

/// Message notifications use the conversation id; call ones are moved past
/// any conversation id so the two never replace each other.
const kCallNotificationBase = 1 << 30;
int callNotificationId(int callId) => kCallNotificationBase + callId;

/// Local notifications shown while the app process is alive but in the
/// background (no push server: nothing arrives once the app was closed).
abstract class AppNotifier {
  Future<void> init();

  /// Taps, including the one that launched the app.
  Stream<NotificationTap> get taps;

  /// Asks for `POST_NOTIFICATIONS` (Android 13+); true when allowed.
  Future<bool> requestPermission();

  Future<void> showMessage({required int conversationId, required String title, required String body});
  Future<void> cancelMessages(Iterable<int> conversationIds);

  /// High-priority notification with "Nghe" / "Từ chối".
  Future<void> showIncomingCall({required int callId, required String title, required String body});
  Future<void> cancelCall(int callId);
}

/// [AppNotifier] on top of `flutter_local_notifications`.
class DeviceNotifier implements AppNotifier {
  DeviceNotifier([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<NotificationTap>.broadcast();
  NotificationTap? _launchTap;
  bool _ready = false;

  static final _messages = AndroidNotificationDetails(
    'messages',
    'Tin nhắn',
    channelDescription: 'Tin nhắn mới khi ứng dụng đang chạy nền',
    icon: 'ic_stat_notify',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.message,
    color: _brand,
  );

  // The ringtone and vibration come from the app's ringer, so the channel
  // stays silent to avoid ringing twice.
  static final _calls = AndroidNotificationDetails(
    'calls',
    'Cuộc gọi đến',
    channelDescription: 'Cuộc gọi đến khi ứng dụng đang chạy nền',
    icon: 'ic_stat_notify',
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.call,
    playSound: false,
    enableVibration: false,
    ongoing: true,
    autoCancel: false,
    timeoutAfter: 60000,
    visibility: NotificationVisibility.public,
    color: _brand,
    actions: [
      // Both open the app: answering needs the microphone prompt, and the
      // plugin runs actions that do not open the app in a separate isolate.
      AndroidNotificationAction(kDeclineAction, 'Từ chối', showsUserInterface: true),
      AndroidNotificationAction(kAnswerAction, 'Nghe', showsUserInterface: true),
    ],
  );

  static final _brand = AppColors.light.primary;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Stream<NotificationTap> get taps async* {
    final launch = _launchTap;
    _launchTap = null;
    if (launch != null) yield launch;
    yield* _taps.stream;
  }

  @override
  Future<void> init() async {
    if (_ready || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
        onDidReceiveNotificationResponse: (r) {
          final tap = parseNotificationTap(r.payload, r.actionId);
          if (tap != null) _taps.add(tap);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final r = launch!.notificationResponse;
        _launchTap = parseNotificationTap(r?.payload, r?.actionId);
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> showMessage({required int conversationId, required String title, required String body}) =>
      _guard(() => _plugin.show(
            id: conversationId,
            title: title,
            body: body,
            notificationDetails: NotificationDetails(android: _messages),
            payload: conversationPayload(conversationId),
          ));

  @override
  Future<void> cancelMessages(Iterable<int> conversationIds) => _guard(() async {
        for (final id in conversationIds) {
          await _plugin.cancel(id: id);
        }
      });

  @override
  Future<void> showIncomingCall({required int callId, required String title, required String body}) =>
      _guard(() => _plugin.show(
            id: callNotificationId(callId),
            title: title,
            body: body,
            notificationDetails: NotificationDetails(android: _calls),
            payload: callPayload(callId),
          ));

  @override
  Future<void> cancelCall(int callId) => _guard(() => _plugin.cancel(id: callNotificationId(callId)));

  Future<void> _guard(Future<void> Function() action) async {
    if (!_ready) return;
    try {
      await action();
    } catch (e) {
      debugPrint('Notification failed: $e');
    }
  }
}
