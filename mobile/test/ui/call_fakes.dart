import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/call/call_device.dart';
import 'package:messenger_mini/features/call/call_media.dart';

/// Stands in for Agora: records calls and draws labelled boxes for video.
class FakeCallMedia extends CallMedia {
  final log = <String>[];
  bool cameraWorks = true;

  @override
  Future<bool> join(CallToken token, {required bool video}) async {
    log.add('join ${token.channelName} video=$video');
    return !video || cameraWorks;
  }

  @override
  Future<void> leave() async => log.add('leave');
  @override
  Future<void> setMuted(bool muted) async => log.add('muted=$muted');
  @override
  Future<void> setSpeaker(bool on) async => log.add('speaker=$on');
  @override
  Future<bool> setCamera(bool on) async {
    log.add('camera=$on');
    return cameraWorks;
  }

  @override
  Future<void> switchCamera() async => log.add('switch');
  @override
  Future<void> renewToken(String token) async => log.add('renew');

  /// Stand-in frames so screenshots look like a video call.
  @override
  Widget localView() => const _FakeVideo(colors: [Color(0xFF3B4A6B), Color(0xFF7C8DB5)], label: 'Bạn');

  @override
  Widget remoteView(int uid) => const _FakeVideo(colors: [Color(0xFF2E5E4E), Color(0xFF9CC5A1)], label: 'Video');
}

class _FakeVideo extends StatelessWidget {
  const _FakeVideo({required this.colors, required this.label});

  final List<Color> colors;
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        ),
        child: Center(
          child: Icon(Icons.person_rounded, size: 64, color: Colors.white.withValues(alpha: 0.5), semanticLabel: label),
        ),
      );
}

class FakeRinger implements Ringer {
  bool ringing = false;
  @override
  Future<void> start() async => ringing = true;
  @override
  Future<void> stop() async => ringing = false;
}

class FakeCallPermissions implements CallPermissions {
  FakeCallPermissions({this.microphone = PermissionOutcome.granted, this.camera = PermissionOutcome.granted});

  PermissionOutcome microphone;
  PermissionOutcome camera;
  int settingsOpened = 0;

  @override
  Future<CallPermissionResult> request({required bool video}) async =>
      CallPermissionResult(microphone: microphone, camera: video ? camera : PermissionOutcome.denied);

  @override
  Future<void> openSettings() async => settingsOpened++;
}
