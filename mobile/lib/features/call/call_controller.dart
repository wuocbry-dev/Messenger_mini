import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/errors.dart';
import 'call_api.dart';
import 'call_device.dart';
import 'call_media.dart';

/// Most people in one call, the caller included (`CallService.MAX_PARTICIPANTS`).
const kMaxCallParticipants = 8;

/// Where my side of the active call is.
enum CallPhase {
  /// I called; nobody has answered yet.
  outgoing,

  /// Answered (or answering); joining the media channel / waiting for media.
  connecting,

  /// Someone else's media arrived.
  inCall,
}

/// The call I am in, plus the state of my controls.
class ActiveCall {
  ActiveCall({
    required this.info,
    required this.initiator,
    required this.phase,
    required this.speakerOn,
    required this.cameraOn,
    this.title,
    bool group = false,
  }) : _group = group || info.isGroup;

  CallInfo info;

  /// The group chat's name, when the call was started from it.
  String? title;
  bool _group;
  final bool initiator;
  CallPhase phase;
  bool muted = false;
  bool speakerOn;
  bool cameraOn;

  /// When the other person's media arrived; the in-call timer counts from here.
  DateTime? connectedAt;
  final Set<int> remoteUids = {};
  final Set<int> remoteVideoUids = {};

  /// People whose microphone is off (Agora uid = user id).
  final Set<int> remoteMutedUids = {};

  /// User ids talking right now (me included), for the tile border.
  Set<int> speaking = const {};

  /// Full screen, or the small bar on top of the app.
  bool minimized = false;

  int get callId => info.callId;
  bool get video => info.video;

  /// Shown as a grid: started in a group chat, moved to one, or more than
  /// two people took part.
  bool get group => _group || info.isGroup;

  /// Seats left under [kMaxCallParticipants].
  int get room => kMaxCallParticipants - info.present.length;

  /// Only someone in the call may ring more people.
  bool canInvite(int? meId) => meId != null && (info.participant(meId)?.joined ?? false);
}

/// 1-to-1 and group voice/video calls (docs/VOICE_CALL.md). Lives above the
/// Navigator so a call survives moving between screens.
///
/// Rules this follows:
/// - the caller asks for an Agora token right after `POST /calls`; the
///   callee only after accepting or joining (the backend refuses earlier);
/// - `INCOMING` caused by me (another device of mine) never rings;
/// - every event carries the full participant list, so the call is rebuilt
///   from the latest one rather than from the order events came in;
/// - once a call reached a final state, later events about it are ignored,
///   so events arriving out of order cannot bring it back;
/// - `GET /calls/active` is asked again on every reconnect, after roster
///   events and when a CALL message arrives, for calls I can still join.
class CallController extends ChangeNotifier implements CallMediaListener {
  CallController({
    required this.api,
    required this.realtime,
    required this.media,
    required this.ringer,
    DateTime Function()? now,
    this.refreshDelay = const Duration(milliseconds: 300),
  }) : _now = now ?? DateTime.now {
    media.listener = this;
  }

  final CallApi api;
  final RealtimeService realtime;
  final CallMedia media;
  final Ringer ringer;
  final DateTime Function() _now;

  /// Bursts of roster events trigger one `/calls/active` request.
  final Duration refreshDelay;
  Timer? _refreshTimer;

  int? _meId;
  int? get meId => _meId;

  /// A call ringing for me (incoming screen).
  CallInfo? incoming;

  /// The call I am in.
  ActiveCall? active;

  /// Running calls in my conversations that I am not in (`joinable`).
  List<CallInfo> joinable = const [];

  /// A call I could join in [conversationId] ("Đang gọi" chip, Join banner).
  CallInfo? joinableIn(int conversationId) {
    if (active?.info.conversationId == conversationId) return null;
    for (final c in joinable) {
      if (c.conversationId == conversationId) return c;
    }
    return null;
  }

  /// Calls I am done with (ended, declined, left); their events no longer count.
  final Set<int> _finished = {};

  /// Calls known to have reached a final state.
  final Set<int> _ended = {};

  /// Whether a ringing [c] may ring me. A call I declined or left only rings
  /// again when someone in the running call invites me back.
  bool _mayRing(CallInfo c) =>
      !_finished.contains(c.callId) || (!_ended.contains(c.callId) && c.status == 'ACCEPTED');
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
      ..add(realtime.onConnected.listen((_) => refreshActive()))
      // A CALL message means a call just finished somewhere.
      ..add(realtime.messages.where((m) => m.type == 'CALL').listen((_) => _scheduleRefresh()));
    refreshActive();
  }

  /// Stops everything (sign-out).
  void detach() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _refreshTimer?.cancel();
    final call = active;
    _meId = null;
    if (call != null) unawaited(media.leave());
    if (incoming != null) unawaited(ringer.stop());
    active = null;
    incoming = null;
    joinable = const [];
    _finished.clear();
    _answerRequested = null;
    _ended.clear();
    _notify();
  }

  // ─── Actions ─────────────────────────────────────────────────────────────

  /// Calls [calleeId] in [conversationId], or every other member of a group
  /// chat when [calleeId] is null. Permissions must already be granted
  /// (see `ensureCallPermissions`); [cameraAllowed] false turns a video call
  /// into audio-only on my side.
  Future<void> startCall({
    required int conversationId,
    int? calleeId,
    required bool video,
    bool cameraAllowed = true,
    String? title,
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
        speakerOn: video || calleeId == null,
        cameraOn: video && cameraAllowed,
        title: title,
        group: calleeId == null,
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

  int? _answerRequested;

  /// "Nghe" on the call notification: the call screen answers [callId] as
  /// soon as it rings here (it may only come back after the reconnect that
  /// follows resuming the app). Permissions are asked by the call screen.
  void requestAnswer(int callId) {
    _answerRequested = callId;
    _notify();
  }

  /// True once, when the ringing call is the one asked to be answered.
  bool takeAnswerRequest() {
    final call = incoming;
    if (call == null || call.callId != _answerRequested) return false;
    _answerRequested = null;
    return true;
  }

  /// "Từ chối" on the call notification.
  Future<void> declineFromNotification(int callId) async {
    if (_answerRequested == callId) _answerRequested = null;
    if (incoming?.callId == callId) await reject();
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
        speakerOn: info.video || info.isGroup,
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

  /// Joins a running call I am not in (`joinable`): missed, declined, left,
  /// or never rung. Someone still being rung accepts instead.
  Future<void> joinCall(int callId, {bool cameraAllowed = true, String? title}) async {
    if (busy) {
      if (incoming?.callId == callId) return accept(cameraAllowed: cameraAllowed);
      _say('Bạn đang trong một cuộc gọi khác.');
      return;
    }
    _finished.remove(callId); // left earlier; joining again is allowed
    try {
      final info = await api.join(callId);
      joinable = [for (final c in joinable) if (c.callId != callId) c];
      final video = info.video && cameraAllowed;
      active = ActiveCall(
        info: info,
        initiator: false,
        phase: CallPhase.connecting,
        speakerOn: true,
        cameraOn: video,
        title: title,
        group: true,
      );
      _notify();
      await _joinMedia(info.callId, video: video);
    } catch (e) {
      _say(friendlyError(e));
      final joined = active;
      if (joined != null && joined.callId == callId) await _finish(callId, endOnServer: true);
      _scheduleRefresh();
    }
  }

  /// Rings [userIds] into the call I am in. Throws so the picker can show
  /// what went wrong. A 1-to-1 call moves to a new group chat.
  Future<void> invite(List<int> userIds) async {
    final call = active;
    if (call == null || userIds.isEmpty) return;
    final info = await api.invite(call.callId, userIds);
    if (active?.callId != info.callId) return;
    call
      ..info = info
      .._group = true;
    _notify();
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
    if (me == null) return;
    final terminal = _isTerminal(e);
    if (terminal) _ended.add(e.callId);
    if (_finished.contains(e.callId)) {
      final reinvited = e.type == 'INCOMING' && !terminal && _mayRing(e);
      if (!reinvited) {
        if (_rosterTypes.contains(e.type)) _scheduleRefresh();
        return;
      }
      _finished.remove(e.callId);
    }

    if (e.type == 'INCOMING') {
      // Sent to the caller too (multi-device sync): never ring myself.
      if (e.actorId == me) return;
      final mine = e.participant(me);
      if (mine == null ? e.callerId == me : !mine.invited) return;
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
          'REJECTED' => call.group ? 'Không ai nhận cuộc gọi.' : 'Người nhận đã từ chối cuộc gọi.',
          'MISSED' => call.initiator ? 'Không có ai trả lời.' : null,
          'CANCELLED' => call.initiator ? null : 'Người gọi đã hủy cuộc gọi.',
          'FAILED' => 'Cuộc gọi không thành công.',
          _ => null,
        };
        if (text != null) _say(text);
        unawaited(_finish(e.callId, endOnServer: false));
        return;
      }
      // I left (or was dropped) from another device: this one stops too.
      final mine = e.participant(me);
      if (mine != null && !mine.present && e.actorId == me) {
        unawaited(_finish(e.callId, endOnServer: false));
        return;
      }
      call.info = e;
      if (e.type == 'CONVERSATION_CHANGED') call._group = true;
      final someoneAnswered = e.participants.any((p) => p.userId != me && p.joined);
      if (call.phase == CallPhase.outgoing && (e.type == 'ACCEPTED' || someoneAnswered)) {
        call.phase = CallPhase.connecting;
      }
      // Someone gone from the call no longer counts as talking or muted.
      for (final p in e.participants) {
        if (!p.joined) {
          call.remoteMutedUids.remove(p.userId);
          call.remoteVideoUids.remove(p.userId);
        }
      }
      if (_rosterTypes.contains(e.type)) _scheduleRefresh();
      _notify();
      return;
    }

    // An event about a call I am not part of (any more): remember finals so a
    // late INCOMING for it does not ring. Roster changes may change what I
    // can join.
    if (terminal) _finished.add(e.callId);
    if (terminal || _rosterTypes.contains(e.type)) _scheduleRefresh();
  }

  /// Events after which the calls I could join may have changed.
  static const _rosterTypes = {
    'ACCEPTED', 'REJECTED', 'CANCELLED', 'MISSED', 'ENDED', 'PARTICIPANT_INVITED', 'PARTICIPANT_JOINED',
    'PARTICIPANT_LEFT', 'PARTICIPANT_DECLINED', 'CONVERSATION_CHANGED',
  };

  void _scheduleRefresh() {
    if (_meId == null || _disposed) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(refreshDelay, refreshActive);
  }

  /// Catches up after being offline (`GET /calls/active`): a call still
  /// ringing for me opens the incoming screen, and running calls I can join
  /// show in the chats.
  Future<void> refreshActive() async {
    final me = _meId;
    if (me == null) return;
    try {
      final res = await api.active();
      if (_meId != me) return; // signed out meanwhile
      joinable = [for (final c in res.joinable) if (c.callId != active?.callId) c];
      for (final c in res.ringing) {
        if (busy) break;
        final mine = c.participant(me);
        if (mine == null ? c.callerId == me : !mine.invited) continue;
        if (!_mayRing(c)) continue;
        _finished.remove(c.callId);
        incoming = c;
        unawaited(ringer.start());
        break;
      }
      _notify();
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
    call.remoteMutedUids.remove(uid);
    // The backend ends the call when fewer than two people remain; wait for ENDED.
    _notify();
  }

  @override
  void onRemoteMuted(int uid, bool muted) {
    final call = active;
    if (call == null) return;
    muted ? call.remoteMutedUids.add(uid) : call.remoteMutedUids.remove(uid);
    _notify();
  }

  @override
  void onSpeaking(Set<int> uids) {
    final call = active;
    final me = _meId;
    if (call == null || me == null) return;
    final now = {
      for (final uid in uids)
        if (uid == 0 || uid == me) ...[if (!call.muted) me] else uid,
    };
    if (setEquals(now, call.speaking)) return;
    call.speaking = now;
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
    // A group call may go on without me: it becomes joinable.
    if (call != null && call.group) _scheduleRefresh();
    if (endOnServer && call != null) {
      try {
        final me = _meId;
        final nobodyAnswered = !call.info.participants.any((p) => p.userId != me && p.joined);
        if (call.initiator && call.phase == CallPhase.outgoing && nobodyAnswered) {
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
    _refreshTimer?.cancel();
    detach();
    _disposed = true;
    _notices.close();
    super.dispose();
  }
}
