import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/core/realtime.dart';
import 'package:messenger_mini/features/call/call_api.dart';
import 'package:messenger_mini/features/call/call_controller.dart';
import 'package:messenger_mini/features/call/call_device.dart';
import 'package:messenger_mini/features/call/call_media.dart';

const me = 1;
const other = 2;

class FakeMedia extends CallMedia {
  final log = <String>[];
  bool cameraWorks = true;

  @override
  Future<bool> join(CallToken token, {required bool video}) async {
    log.add('join ${token.channelName} uid=${token.uid} video=$video');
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
  Future<void> renewToken(String token) async => log.add('renew $token');
  @override
  Widget localView() => const SizedBox();
  @override
  Widget remoteView(int uid) => const SizedBox();
}

class FakeRinger implements Ringer {
  bool ringing = false;
  @override
  Future<void> start() async => ringing = true;
  @override
  Future<void> stop() async => ringing = false;
}

Map<String, dynamic> _call(int id, {int caller = me, String status = 'RINGING', String type = 'VOICE', List<List<Object>>? people}) => {
      'id': id,
      'conversationId': 10,
      'callerId': caller,
      'calleeId': caller == me ? other : me,
      'callType': type,
      'status': status,
      'agoraChannelName': 'call-10-abc',
      'groupCall': false,
      'participants': [
        for (final p in people ?? [[caller, 'JOINED'], [caller == me ? other : me, 'INVITED']])
          {'userId': p[0], 'username': 'u${p[0]}', 'displayName': 'User ${p[0]}', 'state': p[1]},
      ],
    };

CallInfo _event(String type, int id, {int caller = other, String? status, int? actor, String callType = 'VOICE', List<List<Object>>? people}) =>
    CallInfo.fromJson({
      ..._call(id, caller: caller, status: status ?? 'RINGING', type: callType, people: people),
      'callId': id,
      'type': type,
      'actorId': actor,
    });

void main() {
  late List<String> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late FakeMedia media;
  late FakeRinger ringer;
  late RealtimeService realtime;
  late CallController calls;
  late List<String> notices;

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'jwt', 'refreshToken': 'r'});
    requests = [];
    routes = {
      'POST /api/v1/calls': (_) => json(_call(5)),
      'POST /api/v1/calls/5/token': (_) =>
          json({'callId': 5, 'agoraChannelName': 'call-10-abc', 'token': '007tok', 'appId': 'app', 'uid': me, 'expiresInSeconds': 600}),
      'POST /api/v1/calls/7/token': (_) =>
          json({'callId': 7, 'agoraChannelName': 'call-10-xyz', 'token': '007tok7', 'appId': 'app', 'uid': me, 'expiresInSeconds': 600}),
      'POST /api/v1/calls/5/cancel': (_) => json(_call(5, status: 'CANCELLED')),
      'POST /api/v1/calls/5/end': (_) => json(_call(5, status: 'ENDED')),
      'POST /api/v1/calls/7/accept': (_) => json(_call(7, caller: other, status: 'ACCEPTED')),
      'POST /api/v1/calls/7/reject': (_) => json(_call(7, caller: other, status: 'REJECTED')),
      'POST /api/v1/calls/7/end': (_) => json(_call(7, caller: other, status: 'ENDED')),
      'GET /api/v1/calls/active': (_) => json({'ringing': [], 'joinable': []}),
    };
    final client = MockClient((req) async {
      final key = '${req.method} ${req.url.path}';
      requests.add(key);
      final route = routes[key];
      return route == null ? json({'code': 'NOT_FOUND', 'message': key}, 404) : route(req);
    });
    final api = ApiClient(client: client);
    await api.loadSession();
    media = FakeMedia();
    ringer = FakeRinger();
    realtime = RealtimeService(api);
    calls = CallController(api: CallApi(api), realtime: realtime, media: media, ringer: ringer);
    notices = [];
    calls.notices.listen(notices.add);
    calls.attach(me);
    await pumpEventQueue();
    requests.clear();
  });

  tearDown(() => calls.dispose());

  group('outgoing', () {
    test('start → token → join; ACCEPTED then media → in call; hang up ends it', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      expect(requests, ['POST /api/v1/calls', 'POST /api/v1/calls/5/token']);
      expect(media.log, ['join call-10-abc uid=1 video=false']);
      expect(calls.active!.phase, CallPhase.outgoing);
      expect(calls.active!.speakerOn, isFalse, reason: 'voice calls start on the earpiece');

      calls.handleEvent(_event('ACCEPTED', 5, caller: me, status: 'ACCEPTED', actor: other));
      expect(calls.active!.phase, CallPhase.connecting);
      calls.onRemoteJoined(other);
      expect(calls.active!.phase, CallPhase.inCall);
      expect(calls.active!.connectedAt, isNotNull);

      await calls.hangUp();
      expect(requests.last, 'POST /api/v1/calls/5/end');
      expect(media.log.last, 'leave');
      expect(calls.active, isNull);
    });

    test('hanging up while still ringing cancels instead of ending', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      await calls.hangUp();
      expect(requests.last, 'POST /api/v1/calls/5/cancel');
    });

    test('MISSED: "no answer" for the caller, media left, call gone', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: true);
      calls.handleEvent(_event('MISSED', 5, caller: me, status: 'MISSED'));
      await pumpEventQueue();
      expect(notices, ['Không có ai trả lời.']);
      expect(media.log.last, 'leave');
      expect(calls.active, isNull);
    });

    test('a busy callee is reported in Vietnamese and no call is kept', () async {
      routes['POST /api/v1/calls'] = (_) => json({'code': 'CALLEE_BUSY', 'message': 'busy'}, 409);
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      await pumpEventQueue();
      expect(notices, ['Người nhận đang bận.']);
      expect(calls.active, isNull);
      expect(media.log, isEmpty);
    });

    test('a video call without a camera goes on audio only, with a notice', () async {
      media.cameraWorks = false;
      await calls.startCall(conversationId: 10, calleeId: other, video: true);
      await pumpEventQueue();
      expect(calls.active!.cameraOn, isFalse);
      expect(notices.single, contains('chỉ có tiếng'));
    });
  });

  group('incoming', () {
    test('INCOMING rings; accept asks for the token only after accepting', () async {
      calls.handleEvent(_event('INCOMING', 7));
      expect(calls.incoming!.callId, 7);
      expect(ringer.ringing, isTrue);

      await calls.accept();
      expect(requests, ['POST /api/v1/calls/7/accept', 'POST /api/v1/calls/7/token']);
      expect(ringer.ringing, isFalse);
      expect(calls.incoming, isNull);
      expect(calls.active!.phase, CallPhase.connecting);
      expect(media.log, ['join call-10-xyz uid=1 video=false']);
    });

    test('reject stops ringing and tells the server', () async {
      calls.handleEvent(_event('INCOMING', 7));
      await calls.reject();
      expect(requests, ['POST /api/v1/calls/7/reject']);
      expect(ringer.ringing, isFalse);
      expect(calls.incoming, isNull);
    });

    test('my own INCOMING (multi-device sync) never rings', () {
      calls.handleEvent(_event('INCOMING', 7, caller: me));
      calls.handleEvent(_event('INCOMING', 8, caller: other, actor: me));
      expect(calls.incoming, isNull);
      expect(ringer.ringing, isFalse);
    });

    test('the caller cancelling stops the ringing', () {
      calls.handleEvent(_event('INCOMING', 7));
      calls.handleEvent(_event('CANCELLED', 7, status: 'CANCELLED'));
      expect(calls.incoming, isNull);
      expect(ringer.ringing, isFalse);
    });

    test('answered on another device of mine: stop ringing here', () {
      calls.handleEvent(_event('INCOMING', 7));
      calls.handleEvent(_event('ACCEPTED', 7, status: 'ACCEPTED', actor: me, people: [[other, 'JOINED'], [me, 'JOINED']]));
      expect(calls.incoming, isNull);
    });

    test('a second call while busy does not replace the first', () {
      calls.handleEvent(_event('INCOMING', 7));
      calls.handleEvent(_event('INCOMING', 9));
      expect(calls.incoming!.callId, 7);
    });

    test('catching up after reconnect opens a call still ringing for me', () async {
      routes['GET /api/v1/calls/active'] = (_) => json({'ringing': [_call(7, caller: other)], 'joinable': []});
      await calls.refreshRinging();
      expect(calls.incoming!.callId, 7);
      expect(ringer.ringing, isTrue);
    });
  });

  group('order and final states', () {
    test('ENDED arriving before INCOMING: the late INCOMING is ignored', () {
      calls.handleEvent(_event('ENDED', 7, status: 'ENDED'));
      calls.handleEvent(_event('INCOMING', 7));
      expect(calls.incoming, isNull);
      expect(ringer.ringing, isFalse);
    });

    test('after REJECTED a late ACCEPTED cannot revive the call', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      calls.handleEvent(_event('REJECTED', 5, caller: me, status: 'REJECTED'));
      await pumpEventQueue();
      expect(notices, ['Người nhận đã từ chối cuộc gọi.']);
      calls.handleEvent(_event('ACCEPTED', 5, caller: me, status: 'ACCEPTED'));
      expect(calls.active, isNull);
    });

    test('a rejected incoming call cannot ring again', () async {
      calls.handleEvent(_event('INCOMING', 7));
      await calls.reject();
      calls.handleEvent(_event('INCOMING', 7));
      expect(calls.incoming, isNull);
    });
  });

  group('controls', () {
    test('mute, speaker, camera upgrade, token renewal', () async {
      routes['POST /api/v1/calls/5/video'] = (_) => json(_call(5, status: 'ACCEPTED', type: 'VIDEO'));
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      await calls.toggleMute();
      await calls.toggleSpeaker();
      await calls.toggleCamera();
      expect(calls.active!.muted, isTrue);
      expect(calls.active!.cameraOn, isTrue);
      expect(calls.active!.video, isTrue);
      expect(requests, contains('POST /api/v1/calls/5/video'));
      calls.onTokenWillExpire();
      await pumpEventQueue();
      expect(media.log, containsAllInOrder(['muted=true', 'speaker=true', 'camera=true', 'renew 007tok']));
    });

    test('minimize and restore', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      calls.minimize();
      expect(calls.active!.minimized, isTrue);
      calls.restore();
      expect(calls.active!.minimized, isFalse);
    });

    test('sign-out leaves the call and forgets it', () async {
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      calls.detach();
      await pumpEventQueue();
      expect(calls.active, isNull);
      expect(media.log.last, 'leave');
    });
  });

  test('events over STOMP reach the controller', () async {
    realtime.debugEmit(_event('INCOMING', 7));
    await pumpEventQueue();
    expect(calls.incoming?.callId, 7);
  });
}
