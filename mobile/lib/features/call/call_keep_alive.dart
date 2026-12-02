import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'call_controller.dart';

/// Keeps a call going while the app is in the background: an Android
/// foreground service with an "Đang trong cuộc gọi" notification (types
/// microphone, plus camera while it is used), and the screen kept on during
/// video.
abstract class CallKeepAlive {
  /// Starts the service, or updates it when already running.
  Future<void> start({required String title, required bool camera});
  Future<void> stop();
  Future<void> keepScreenOn(bool on);
}

/// `CallService` / `MainActivity` through the `messenger_mini/call` channel.
class NativeCallKeepAlive implements CallKeepAlive {
  static const _channel = MethodChannel('messenger_mini/call');

  Future<void> _call(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } catch (e) {
      // Without the service the call still works while the app is open.
      debugPrint('Call keep-alive $method failed: $e');
    }
  }

  @override
  Future<void> start({required String title, required bool camera}) =>
      _call('startService', {'title': title, 'camera': camera});

  @override
  Future<void> stop() => _call('stopService');

  @override
  Future<void> keepScreenOn(bool on) => _call('keepScreenOn', {'on': on});
}

/// What the service should show for the call in progress.
@immutable
class KeepAliveState {
  const KeepAliveState({required this.title, required this.camera, required this.screenOn});

  final String title;

  /// My camera is on (the service then also declares the camera type).
  final bool camera;

  /// Video on either side: keep the screen from sleeping.
  final bool screenOn;

  static KeepAliveState? of(ActiveCall? call, int? meId) {
    if (call == null) return null;
    final video = call.cameraOn || call.remoteVideoUids.isNotEmpty;
    return KeepAliveState(title: callPeerTitle(call, meId), camera: call.cameraOn, screenOn: video);
  }

  @override
  bool operator ==(Object other) =>
      other is KeepAliveState && other.title == title && other.camera == camera && other.screenOn == screenOn;

  @override
  int get hashCode => Object.hash(title, camera, screenOn);
}

/// Who the call is with, for the ongoing notification.
String callPeerTitle(ActiveCall call, int? meId) {
  if (call.group) {
    final t = call.title?.trim();
    return t == null || t.isEmpty ? 'Cuộc gọi nhóm' : t;
  }
  final other = meId == null ? null : call.info.other(meId);
  return other?.displayName ?? 'Cuộc gọi';
}

/// Starts, updates and stops [keepAlive] as the active call changes.
class CallKeepAliveSync {
  CallKeepAliveSync(this.calls, this.keepAlive) {
    calls.addListener(_sync);
    _sync();
  }

  final CallController calls;
  final CallKeepAlive keepAlive;
  KeepAliveState? _current;

  void _sync() {
    final next = KeepAliveState.of(calls.active, calls.meId);
    final prev = _current;
    if (next == prev) return;
    _current = next;
    if (next == null) {
      keepAlive.keepScreenOn(false);
      keepAlive.stop();
      return;
    }
    if (prev == null || prev.title != next.title || prev.camera != next.camera) {
      keepAlive.start(title: next.title, camera: next.camera);
    }
    if (prev?.screenOn != next.screenOn) keepAlive.keepScreenOn(next.screenOn);
  }

  void dispose() {
    calls.removeListener(_sync);
    if (_current != null) {
      keepAlive.keepScreenOn(false);
      keepAlive.stop();
    }
  }
}
