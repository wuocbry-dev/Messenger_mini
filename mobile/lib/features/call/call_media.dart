import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';

/// What the media layer reports back to the call controller.
abstract class CallMediaListener {
  void onRemoteJoined(int uid);
  void onRemoteLeft(int uid);
  void onRemoteVideo(int uid, bool on);

  /// [uid] turned their microphone off or on.
  void onRemoteMuted(int uid, bool muted);

  /// Who is talking right now; `0` is me.
  void onSpeaking(Set<int> uids);

  /// The Agora token expires soon: fetch a new one and call [CallMedia.renewToken].
  void onTokenWillExpire();
  void onMediaError(String message);
}

/// Audio/video transport for one call. Agora on the device; a fake in tests.
abstract class CallMedia {
  CallMediaListener? listener;

  /// Joins the channel with the backend's token. Returns false when [video]
  /// was asked for but the camera could not start (the call goes on with
  /// audio only).
  Future<bool> join(CallToken token, {required bool video});
  Future<void> leave();
  Future<void> setMuted(bool muted);
  Future<void> setSpeaker(bool on);

  /// Starts or stops publishing the camera. False when it could not start.
  Future<bool> setCamera(bool on);
  Future<void> switchCamera();
  Future<void> renewToken(String token);

  /// My camera preview.
  Widget localView();

  /// Video of [uid].
  Widget remoteView(int uid);
}

/// Agora RTC: one engine per call, released when the call ends.
class AgoraCallMedia extends CallMedia {
  RtcEngine? _engine;
  String? _channel;

  // Agora reports my volume and the others' in separate callbacks.
  Set<int> _localSpeaking = {};
  Set<int> _remoteSpeaking = {};

  void _onVolumes(List<AudioVolumeInfo> speakers) {
    // Volume 0–255; above ~40 is someone talking rather than room noise.
    final talking = {
      for (final s in speakers)
        if ((s.volume ?? 0) > 40 && (s.uid != 0 || (s.vad ?? 1) == 1)) s.uid ?? 0,
    };
    final local = speakers.any((s) => (s.uid ?? 0) == 0);
    if (local) {
      _localSpeaking = talking;
    } else {
      _remoteSpeaking = talking;
    }
    listener?.onSpeaking({..._localSpeaking, ..._remoteSpeaking});
  }

  @override
  Future<bool> join(CallToken token, {required bool video}) async {
    final engine = createAgoraRtcEngine();
    _engine = engine;
    _channel = token.channelName;
    await engine.initialize(RtcEngineContext(
      appId: token.appId,
      channelProfile: ChannelProfileType.channelProfileCommunication,
    ));
    engine.registerEventHandler(RtcEngineEventHandler(
      onUserJoined: (_, uid, _) => listener?.onRemoteJoined(uid),
      onUserOffline: (_, uid, _) => listener?.onRemoteLeft(uid),
      onRemoteVideoStateChanged: (_, uid, state, _, _) => listener?.onRemoteVideo(
        uid,
        state == RemoteVideoState.remoteVideoStateStarting || state == RemoteVideoState.remoteVideoStateDecoding,
      ),
      onUserMuteAudio: (_, uid, muted) => listener?.onRemoteMuted(uid, muted),
      onAudioVolumeIndication: (_, speakers, _, _) => _onVolumes(speakers),
      onTokenPrivilegeWillExpire: (_, _) => listener?.onTokenWillExpire(),
      onError: (err, msg) {
        // Warnings-level noise is common; only surface hard failures.
        if (err == ErrorCodeType.errJoinChannelRejected || err == ErrorCodeType.errInvalidToken) {
          listener?.onMediaError(msg);
        }
      },
    ));
    await engine.enableAudio();
    // Speaking indicator for group calls (the tile border).
    await engine.enableAudioVolumeIndication(interval: 400, smooth: 3, reportVad: true);
    var cameraOk = false;
    if (video) {
      try {
        await engine.enableVideo();
        await engine.startPreview();
        cameraOk = true;
      } catch (_) {
        cameraOk = false;
      }
    }
    await engine.setDefaultAudioRouteToSpeakerphone(video);
    await engine.joinChannel(
      token: token.token,
      channelId: token.channelName,
      // The token is bound to this numeric user id.
      uid: token.uid,
      options: ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        publishMicrophoneTrack: true,
        publishCameraTrack: cameraOk,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );
    return !video || cameraOk;
  }

  @override
  Future<void> leave() async {
    final engine = _engine;
    _engine = null;
    _channel = null;
    _localSpeaking = {};
    _remoteSpeaking = {};
    if (engine == null) return;
    try {
      await engine.leaveChannel();
    } catch (_) {}
    await engine.release();
  }

  @override
  Future<void> setMuted(bool muted) async => _engine?.muteLocalAudioStream(muted);

  @override
  Future<void> setSpeaker(bool on) async => _engine?.setEnableSpeakerphone(on);

  @override
  Future<bool> setCamera(bool on) async {
    final engine = _engine;
    if (engine == null) return false;
    try {
      if (on) {
        await engine.enableVideo();
        await engine.startPreview();
      }
      await engine.enableLocalVideo(on);
      await engine.updateChannelMediaOptions(ChannelMediaOptions(publishCameraTrack: on));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> switchCamera() async => _engine?.switchCamera();

  @override
  Future<void> renewToken(String token) async => _engine?.renewToken(token);

  @override
  Widget localView() {
    final engine = _engine;
    if (engine == null) return const SizedBox.shrink();
    return AgoraVideoView(controller: VideoViewController(rtcEngine: engine, canvas: const VideoCanvas(uid: 0)));
  }

  @override
  Widget remoteView(int uid) {
    final engine = _engine;
    if (engine == null) return const SizedBox.shrink();
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: engine,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: _channel),
      ),
    );
  }
}
