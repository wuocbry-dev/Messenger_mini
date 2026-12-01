import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Ringtone and vibration while a call rings for me.
abstract class Ringer {
  Future<void> start();
  Future<void> stop();
}

/// Uses the phone's default ringtone through `MainActivity` (channel
/// `messenger_mini/ringer`).
class NativeRinger implements Ringer {
  static const _channel = MethodChannel('messenger_mini/ringer');

  @override
  Future<void> start() async {
    try {
      await _channel.invokeMethod<void>('start');
    } catch (_) {
      // No ringtone is not a reason to miss the call: the screen still shows.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}

/// Result of asking for call permissions.
enum PermissionOutcome { granted, denied, permanentlyDenied }

class CallPermissionResult {
  const CallPermissionResult({required this.microphone, required this.camera});

  final PermissionOutcome microphone;

  /// Only meaningful for video calls.
  final PermissionOutcome camera;

  bool get canCall => microphone == PermissionOutcome.granted;
  bool get canUseCamera => camera == PermissionOutcome.granted;
}

/// Runtime permissions, asked right before a call starts.
abstract class CallPermissions {
  Future<CallPermissionResult> request({required bool video});
  Future<void> openSettings();
}

class DeviceCallPermissions implements CallPermissions {
  static PermissionOutcome _outcome(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return PermissionOutcome.granted;
    if (s.isPermanentlyDenied || s.isRestricted) return PermissionOutcome.permanentlyDenied;
    return PermissionOutcome.denied;
  }

  @override
  Future<CallPermissionResult> request({required bool video}) async {
    final statuses = await [
      Permission.microphone,
      if (video) Permission.camera,
      // Bluetooth headsets (Android 12+); a refusal does not block the call.
      Permission.bluetoothConnect,
    ].request();
    return CallPermissionResult(
      microphone: _outcome(statuses[Permission.microphone] ?? PermissionStatus.denied),
      camera: video ? _outcome(statuses[Permission.camera] ?? PermissionStatus.denied) : PermissionOutcome.denied,
    );
  }

  @override
  Future<void> openSettings() => openAppSettings();
}
