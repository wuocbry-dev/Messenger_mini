import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/errors.dart';
import 'call_api.dart';
import 'call_device.dart';
import 'call_media.dart';

/// Where my side of the active call is.
enum CallPhase {
  /// I called; the other person is being rung.
  outgoing,

  /// Answered (or answering); joining the media channel / waiting for them.
  connecting,

  /// Both of us are in the channel.
  inCall,
}

/// The call I am in, plus the state of my controls.
class ActiveCall {
  ActiveCall({required this.info, required this.initiator, required this.phase, required this.speakerOn, required this.cameraOn});

  CallInfo info;
  final bool initiator;
  CallPhase phase;
  bool muted = false;
  bool speakerOn;
  bool cameraOn;

  /// When the other person's media arrived; the in-call timer counts from here.
  DateTime? connectedAt;
  final Set<int> remoteUids = {};
  final Set<int> remoteVideoUids = {};

  /// Full screen, or the small bar on top of the app.
  bool minimized = false;

  int get callId => info.callId;
  bool get video => info.video;
}

/// 1-to-1 voice and video calls (docs/VOICE_CALL.md). Lives above the
/// Navigator so a call survives moving between screens.
///
/// Rules this follows:
/// - the caller asks for an Agora token right after `POST /calls`; the
///   callee only after accepting (the backend refuses earlier);
/// - `INCOMING` caused by me (another device of mine) never rings;
/// - once a call reached a final state, later events about it are ignored,
///   so events arriving out of order cannot bring it back.
class CallController extends ChangeNotifier implements CallMediaListener {
  CallController({
    required this.api,
    required this.realtime,
    required this.media,
    required this.ringer,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    media.listener = this;
  }

  final CallApi api;
  final RealtimeService realtime;
  final CallMedia media;
  final Ringer ringer;
  final DateTime Function() _now;

  int? _meId;
  int? get meId => _meId;

  /// A call ringing for me (incoming screen).
  CallInfo? incoming;

  /// The call I am in.
  ActiveCall? active;

  /// Calls that reached a final state; their events no longer count.
  final Set<int> _finished = {};
  final List<StreamSubscription<dynamic>> _subs = [];
  final _notices = StreamController<String>.broadcast();
  bool _disposed = false;

  /// Short messages for a snackbar ("Không có ai trả lời", errors, ...).
  Stream<String> get notices => _notices.stream;

  bool get busy => active != null || incoming != null;

  /// Starts listening for [meId]'s calls (after sign-in).
  void attach(int meId) {
    if (_meId == meId) return;
    detach();
    _meId = meId;
    _subs
      ..add(realtime.calls.listen(handleEvent))
      ..add(realtime.onConnected.listen((_) => refreshRinging()));
    refreshRinging();
  }

  /// Stops everything (sign-out).
  void detach() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    final call = active;
    _meId = null;
    if (call != null) unawaited(media.leave());
    if (incoming != null) unawaited(ringer.stop());
    active = null;
    incoming = null;
    _finished.clear();
    _notify();
  }

  // ─── Actions ─────────────────────────────────────────────────────────────

  /// Calls [calleeId] in [conversationId]. Permissions must already be granted
  /// (see `ensureCallPermissions`); [cameraAllowed] false turns a video call
  /// into audio-only on my side.
  Future<void> startCall({
    required int conversationId,
    required int calleeId,
    required bool video,
    bool cameraAllowed = true,
  }) async {
    if (busy) {
      _say('Bạn đang trong một cuộc gọi khác.');
      return;
    }
    try {
      final info = await api.start(conversationId: conversationId, calleeId: calleeId, video: video);
      if (_finished.contains(info.callId)) return; // e.g. ended before the answer came back
      active = ActiveCall(
        info: info,
        initiator: true,
        phase: CallPhase.outgoing,
        speakerOn: video,
        cameraOn: video && cameraAllowed,
      );
      _notify();
      // The caller may get its token while still ringing (VOICE_CALL.md).
      await _joinMedia(info.callId, video: video && cameraAllowed);
    } catch (e) {
      _say(friendlyError(e));
      final call = active;
      if (call != null) await _finish(call.callId, endOnServer: true);
    }
  }

  /// Answers the ringing call.
  Future<void> accept({bool cameraAllowed = true}) async {
    final call = incoming;
    if (call == null) return;
    incoming = null;
    await ringer.stop();
    _notify();
    try {
      final info = await api.accept(call.callId);
      if (_finished.contains(info.callId)) return;
      final video = info.video && cameraAllowed;
      active = ActiveCall(
        info: info,
        initiator: false,
        phase: CallPhase.connecting,
        speakerOn: info.video,
        cameraOn: video,
      );
      _notify();
      // Only now: the backend refuses a callee token before ACCEPTED.
      await _joinMedia(info.callId, video: video);
    } catch (e) {
      _say(friendlyError(e));
      // Could not get in: leave so the caller is not left waiting.
      final joined = active;
      if (joined != null) {
        await _finish(joined.callId, endOnServer: true);
      } else {
        _finished.add(call.callId);
      }
    }
  }

  Future<void> reject() async {
    final call = incoming;
    if (call == null) return;
    incoming = null;
    _finished.add(call.callId);
    await ringer.stop();
    _notify();
    try {
      await api.reject(call.callId);
    } catch (e) {
      _say(friendlyError(e));
    }
  }

  /// Cancels while ringing (caller) or ends the running call.
  Future<void> hangUp() async {
    final call = active;
    if (call == null) return;
    await _finish(call.callId, endOnServer: true);
  }

  Future<void> toggleMute() async {
    final call = active;
    if (call == null) return;
    call.muted = !call.muted;
    _notify();
    await media.setMuted(call.muted);
  }

  Future<void> toggleSpeaker() async {
    final call = active;
    if (call == null) return;
    call.speakerOn = !call.speakerOn;
    _notify();
    await media.setSpeaker(call.speakerOn);
  }

  /// Camera on/off. Turning it on in a voice call upgrades the call to video.
  Future<void> toggleCamera() async {
    final call = active;
    if (call == null) return;
    final on = !call.cameraOn;
    if (on && !call.video) {
      try {
        call.info = await api.upgradeToVideo(call.callId);
      } catch (e) {
        _say(friendlyError(e));
        return;
      }
    }
    final ok = await media.setCamera(on);
    if (on && !ok) {
      _say('Không mở được camera, cuộc gọi tiếp tục chỉ có tiếng.');
      return;
    }
    call.cameraOn = on;
    if (on) call.speakerOn = true;
    _notify();
  }

  Future<void> switchCamera() => media.switchCamera();

  void minimize() {
    final call = active;
    if (call == null || call.minimized) return;
    call.minimized = true;
    _notify();
  }

  void restore() {
    final call = active;
    if (call == null || !call.minimized) return;
    call.minimized = false;
    _notify();
  }

  // ─── Server events ───────────────────────────────────────────────────────

  static const _terminalTypes = {'REJECTED', 'CANCELLED', 'MISSED', 'ENDED'};

  bool _isTerminal(CallInfo e) => _terminalTypes.contains(e.type) || e.isTerminal;

  /// Applies a `CallEvent` from `/user/queue/calls`.
  void handleEvent(CallInfo e) {
    final me = _meId;
    if (me == null || _finished.contains(e.callId)) return;
    final terminal = _isTerminal(e);

    if (e.type == 'INCOMING') {
      // Sent to the caller too (multi-device sync): never ring myself.
      if (e.callerId == me || e.actorId == me) return;
      if (terminal) {
        _finished.add(e.callId);
        return;
      }
      if (busy) return; // the backend marks me busy for the others
      incoming = e;
      unawaited(ringer.start());
      _notify();
      return;
    }

    final ringing = incoming;
    if (ringing != null && ringing.callId == e.callId) {
      final answeredElsewhere = e.actorId == me && (e.type == 'ACCEPTED' || e.type == 'PARTICIPANT_JOINED');
      final stillRingingMe = e.participants.isEmpty || e.participant(me)?.state == 'INVITED';
      if (terminal || answeredElsewhere || !stillRingingMe) {
        if (terminal) _finished.add(e.callId);
        incoming = null;
        unawaited(ringer.stop());
      } else {
        incoming = e;
      }
      _notify();
      return;
    }

    final call = active;
    if (call != null && call.callId == e.callId) {
      if (terminal) {
        final text = switch (e.type ?? e.status) {
          'REJECTED' => 'Người nhận đã từ chối cuộc gọi.',
          'MISSED' => call.initiator ? 'Không có ai trả lời.' : null,
          'CANCELLED' => call.initiator ? null : 'Người gọi đã hủy cuộc gọi.',
          'FAILED' => 'Cuộc gọi không thành công.',
          _ => null,
        };
        if (text != null) _say(text);
        unawaited(_finish(e.callId, endOnServer: false));
        return;
      }
      call.info = e;
      if (e.type == 'ACCEPTED' && call.phase == CallPhase.outgoing) call.phase = CallPhase.connecting;
      _notify();
      return;
    }

    // An event about a call I am not part of (any more): remember finals so a
    // late INCOMING for it does not ring.
    if (terminal) _finished.add(e.callId);
  }

  /// Catches up after being offline: a call still ringing for me opens the
  /// incoming screen (`GET /calls/active`).
  Future<void> refreshRinging() async {
    final me = _meId;
    if (me == null || busy) return;
    try {
      final list = await api.ringing();
      for (final c in list) {
        if (c.callerId == me || _finished.contains(c.callId) || busy) continue;
        incoming = c;
        unawaited(ringer.start());
        _notify();
        break;
      }
    } catch (_) {
      // Offline: the next reconnect tries again.
    }
  }

  // ─── Media ───────────────────────────────────────────────────────────────

  Future<void> _joinMedia(int callId, {required bool video}) async {
    final token = await api.token(callId);
    if (active?.callId != callId) return; // hung up meanwhile
    final cameraOk = await media.join(token, video: video);
    final call = active;
    if (call == null || call.callId != callId) {
      await media.leave();
      return;
    }
    if (video && !cameraOk) {
      call.cameraOn = false;
      _say('Không mở được camera, cuộc gọi tiếp tục chỉ có tiếng.');
    }
    _notify();
  }

  @override
  void onRemoteJoined(int uid) {
    final call = active;
    if (call == null) return;
    call.remoteUids.add(uid);
    call.phase = CallPhase.inCall;
    call.connectedAt ??= _now();
    _notify();
  }

  @override
  void onRemoteLeft(int uid) {
    final call = active;
    if (call == null) return;
    call.remoteUids.remove(uid);
    call.remoteVideoUids.remove(uid);
    // The backend ends a 1-to-1 call when one side leaves; wait for ENDED.
    _notify();
  }

  @override
  void onRemoteVideo(int uid, bool on) {
    final call = active;
    if (call == null) return;
    on ? call.remoteVideoUids.add(uid) : call.remoteVideoUids.remove(uid);
    _notify();
  }

  @override
  void onTokenWillExpire() {
    final call = active;
    if (call == null) return;
    unawaited(() async {
      try {
        final token = await api.token(call.callId);
        if (active?.callId == call.callId) await media.renewToken(token.token);
      } catch (_) {
        // Agora keeps the call until the old token really expires; retry on the next warning.
      }
    }());
  }

  @override
  void onMediaError(String message) {
    _say('Mất kết nối âm thanh của cuộc gọi.');
    final call = active;
    if (call != null) unawaited(_finish(call.callId, endOnServer: true));
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  /// Ends [callId] here; [endOnServer] also tells the backend (cancel while
  /// I am still ringing them, otherwise end).
  Future<void> _finish(int callId, {required bool endOnServer}) async {
    if (_finished.contains(callId) && active?.callId != callId) return;
    _finished.add(callId);
    final call = active?.callId == callId ? active : null;
    active = call == null ? active : null;
    if (incoming?.callId == callId) {
      incoming = null;
      unawaited(ringer.stop());
    }
    _notify();
    if (call != null) await media.leave();
    if (endOnServer && call != null) {
      try {
        if (call.initiator && call.phase == CallPhase.outgoing) {
          await api.cancel(callId);
        } else {
          await api.end(callId);
        }
      } catch (_) {
        // Already over on the server (e.g. it timed out first).
      }
    }
  }

  void _say(String text) {
    if (!_disposed) _notices.add(text);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    detach();
    _disposed = true;
    _notices.close();
    super.dispose();
  }
}
