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
import 'package:messenger_mini/features/call/group_call.dart';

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

/// A group call (conversation 30) as REST or as a realtime event:
/// [people] maps user id → state.
Map<String, dynamic> _groupJson(int id, Map<int, String> people,
        {int caller = me, String status = 'ACCEPTED', int conversation = 30, String callType = 'VOICE'}) =>
    {
      'id': id,
      'conversationId': conversation,
      'callerId': caller,
      'calleeId': null,
      'callType': callType,
      'status': status,
      'agoraChannelName': 'call-$conversation-g',
      'groupCall': true,
      'participants': [
        for (final e in people.entries) {'userId': e.key, 'username': 'u${e.key}', 'displayName': 'User ${e.key}', 'state': e.value},
      ],
    };

CallInfo _groupEvent(String type, int id, Map<int, String> people,
        {int caller = me, String status = 'ACCEPTED', int? actor, int conversation = 30, String callType = 'VOICE'}) =>
    CallInfo.fromJson({
      ..._groupJson(id, people, caller: caller, status: status, conversation: conversation, callType: callType),
      'groupCall': null, // events do not say; the participant list does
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
  late Map<String, String> bodies;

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
    bodies = {};
    final client = MockClient((req) async {
      final key = '${req.method} ${req.url.path}';
      requests.add(key);
      bodies[key] = req.body;
      final route = routes[key];
      return route == null ? json({'code': 'NOT_FOUND', 'message': key}, 404) : route(req);
    });
    final api = ApiClient(client: client);
    await api.loadSession();
    media = FakeMedia();
    ringer = FakeRinger();
    realtime = RealtimeService(api);
    calls = CallController(api: CallApi(api), realtime: realtime, media: media, ringer: ringer, refreshDelay: Duration.zero);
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
      await calls.refreshActive();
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

  group('group calls', () {
    const a = 3, b = 4;

    setUp(() {
      routes['POST /api/v1/calls'] = (_) => json(_groupJson(9, {me: 'JOINED', other: 'INVITED', a: 'INVITED'}, status: 'RINGING'));
      routes['POST /api/v1/calls/9/token'] = (_) =>
          json({'callId': 9, 'agoraChannelName': 'call-30-g', 'token': '007g', 'appId': 'app', 'uid': me, 'expiresInSeconds': 600});
      routes['POST /api/v1/calls/9/end'] = (_) => json(_groupJson(9, {me: 'LEFT', other: 'JOINED', a: 'JOINED'}));
      routes['POST /api/v1/calls/9/cancel'] = (_) => json(_groupJson(9, {me: 'JOINED'}, status: 'CANCELLED'));
    });

    test('starting in a group chat leaves calleeId out and rings everyone', () async {
      await calls.startCall(conversationId: 30, video: false, title: 'Nhóm đồ án');
      expect(requests, ['POST /api/v1/calls', 'POST /api/v1/calls/9/token']);
      expect(jsonDecode(bodies['POST /api/v1/calls']!), {'conversationId': 30, 'calleeId': null, 'callType': 'VOICE'});
      final call = calls.active!;
      expect(call.group, isTrue);
      expect(call.title, 'Nhóm đồ án');
      expect(call.speakerOn, isTrue, reason: 'a group call is on the loudspeaker');
      expect(call.info.present.length, 3);
      expect(call.room, 5);
    });

    test('roster events rebuild the call: invited, joined, declined, left, then ENDED', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('PARTICIPANT_INVITED', 9, {me: 'JOINED', other: 'INVITED', a: 'INVITED', b: 'INVITED'}, status: 'RINGING', actor: me));
      expect(calls.active!.info.present.length, 4);
      expect(calls.active!.phase, CallPhase.outgoing);

      calls.handleEvent(_groupEvent('ACCEPTED', 9, {me: 'JOINED', other: 'JOINED', a: 'INVITED', b: 'INVITED'}, actor: other));
      expect(calls.active!.phase, CallPhase.connecting);

      // One decline in a group does not end the call.
      calls.handleEvent(_groupEvent('PARTICIPANT_DECLINED', 9, {me: 'JOINED', other: 'JOINED', a: 'DECLINED', b: 'INVITED'}, actor: a));
      expect(calls.active, isNotNull);
      expect(calls.active!.info.participant(a)!.state, 'DECLINED');

      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 9, {me: 'JOINED', other: 'JOINED', a: 'DECLINED', b: 'JOINED'}, actor: b));
      expect(calls.active!.info.present.where((p) => p.joined).length, 3);

      calls.handleEvent(_groupEvent('PARTICIPANT_LEFT', 9, {me: 'JOINED', other: 'LEFT', a: 'DECLINED', b: 'JOINED'}, actor: other));
      expect(calls.active, isNotNull, reason: 'two people are still in it');

      // Fewer than two left: the server ends it.
      calls.handleEvent(_groupEvent('ENDED', 9, {me: 'JOINED', other: 'LEFT', a: 'DECLINED', b: 'LEFT'}, status: 'ENDED', actor: b));
      await pumpEventQueue();
      expect(calls.active, isNull);
      expect(media.log.last, 'leave');
      expect(requests.where((r) => r.endsWith('/end') || r.endsWith('/cancel')), isEmpty, reason: 'the server already ended it');
    });

    test('the caller hanging up after someone answered ends (not cancels) the call', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 9, {me: 'JOINED', other: 'JOINED', a: 'INVITED'}, actor: other));
      await calls.hangUp();
      expect(requests.last, 'POST /api/v1/calls/9/end');
    });

    test('everyone declining: REJECTED ends it with a group wording', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('REJECTED', 9, {me: 'JOINED', other: 'DECLINED', a: 'DECLINED'}, status: 'REJECTED', actor: a));
      await pumpEventQueue();
      expect(calls.active, isNull);
      expect(notices, ['Không ai nhận cuộc gọi.']);
    });

    test('CONVERSATION_CHANGED: a 1-to-1 call moves to the new group chat', () async {
      routes['POST /api/v1/calls'] = (_) => json(_call(5));
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      expect(calls.active!.group, isFalse);
      calls.handleEvent(_groupEvent('CONVERSATION_CHANGED', 5, {me: 'JOINED', other: 'JOINED', a: 'INVITED'}, actor: other, conversation: 31));
      expect(calls.active!.info.conversationId, 31);
      expect(calls.active!.group, isTrue);
    });

    test('invite: POST /invite with the ids, call becomes a group', () async {
      routes['POST /api/v1/calls'] = (_) => json(_call(5));
      routes['POST /api/v1/calls/5/invite'] =
          (_) => json(_groupJson(5, {me: 'JOINED', other: 'JOINED', a: 'INVITED', b: 'INVITED'}, conversation: 31));
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      await calls.invite([a, b]);
      expect(jsonDecode(bodies['POST /api/v1/calls/5/invite']!), {'userIds': [a, b]});
      expect(calls.active!.group, isTrue);
      expect(calls.active!.info.conversationId, 31);
      expect(calls.active!.room, 4);
    });

    test('invite errors reach the caller (the picker shows them)', () async {
      routes['POST /api/v1/calls'] = (_) => json(_call(5));
      routes['POST /api/v1/calls/5/invite'] = (_) => json({'code': 'CALL_TOO_LARGE', 'message': 'x'}, 400);
      await calls.startCall(conversationId: 10, calleeId: other, video: false);
      expect(() => calls.invite([a]), throwsA(isA<Exception>()));
    });

    test('only someone JOINED may invite', () async {
      await calls.startCall(conversationId: 30, video: false);
      expect(calls.active!.canInvite(me), isTrue);
      calls.active!.info = _groupEvent('PARTICIPANT_JOINED', 9, {me: 'INVITED', other: 'JOINED'});
      expect(calls.active!.canInvite(me), isFalse);
    });

    test('joinable calls from /calls/active; join → token → channel', () async {
      final running = _groupJson(12, {other: 'JOINED', a: 'JOINED'}, caller: other, conversation: 30);
      routes['GET /api/v1/calls/active'] = (_) => json({'ringing': [], 'joinable': [running]});
      routes['POST /api/v1/calls/12/join'] = (_) => json(_groupJson(12, {other: 'JOINED', a: 'JOINED', me: 'JOINED'}, caller: other));
      routes['POST /api/v1/calls/12/token'] = (_) =>
          json({'callId': 12, 'agoraChannelName': 'call-30-g', 'token': '007j', 'appId': 'app', 'uid': me, 'expiresInSeconds': 600});
      await calls.refreshActive();
      expect(calls.joinableIn(30)?.callId, 12);
      expect(calls.joinableIn(10), isNull);
      expect(calls.incoming, isNull, reason: 'a joinable call does not ring');

      requests.clear();
      await calls.joinCall(12);
      expect(requests, ['POST /api/v1/calls/12/join', 'POST /api/v1/calls/12/token']);
      expect(calls.active!.group, isTrue);
      expect(calls.active!.phase, CallPhase.connecting);
      expect(calls.joinableIn(30), isNull);
      expect(media.log.last, 'join call-30-g uid=1 video=false');
    });

    test('roster events about calls I am not in refresh what I can join', () async {
      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 12, {other: 'JOINED', a: 'JOINED'}, caller: other, actor: a));
      await pumpEventQueue();
      expect(requests, ['GET /api/v1/calls/active']);
    });

    test('a burst of roster events is one request', () async {
      for (final type in ['ACCEPTED', 'PARTICIPANT_JOINED', 'PARTICIPANT_LEFT']) {
        calls.handleEvent(_groupEvent(type, 12, {other: 'JOINED', a: 'JOINED'}, caller: other, actor: a));
      }
      await pumpEventQueue();
      expect(requests, ['GET /api/v1/calls/active']);
    });

    test('leaving a group call that goes on makes it joinable again', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 9, {me: 'JOINED', other: 'JOINED', a: 'JOINED'}, actor: other));
      await calls.hangUp();
      await pumpEventQueue();
      expect(requests, containsAllInOrder(['POST /api/v1/calls/9/end', 'GET /api/v1/calls/active']));
    });

    test('invited back into a call I left: it rings again', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 9, {me: 'JOINED', other: 'JOINED', a: 'JOINED'}, actor: other));
      await calls.hangUp();
      calls.handleEvent(_groupEvent('PARTICIPANT_LEFT', 9, {me: 'LEFT', other: 'JOINED', a: 'JOINED'}, actor: me));
      expect(calls.incoming, isNull);
      calls.handleEvent(_groupEvent('INCOMING', 9, {me: 'INVITED', other: 'JOINED', a: 'JOINED'}, actor: a));
      expect(calls.incoming?.callId, 9);
      expect(ringer.ringing, isTrue);
    });

    test('left on another device of mine: this one leaves too, without telling the server', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.handleEvent(_groupEvent('PARTICIPANT_JOINED', 9, {me: 'JOINED', other: 'JOINED', a: 'JOINED'}, actor: other));
      requests.clear();
      calls.handleEvent(_groupEvent('PARTICIPANT_LEFT', 9, {me: 'LEFT', other: 'JOINED', a: 'JOINED'}, actor: me));
      await pumpEventQueue();
      expect(calls.active, isNull);
      expect(media.log.last, 'leave');
      expect(requests.where((r) => r.startsWith('POST')), isEmpty);
    });

    test('added to a running call: rings with the inviter; MEDIA_UPGRADED makes it video', () async {
      routes['POST /api/v1/calls/12/accept'] = (_) => json(_groupJson(12, {other: 'JOINED', a: 'JOINED', me: 'JOINED'}, caller: other));
      routes['POST /api/v1/calls/12/token'] = (_) =>
          json({'callId': 12, 'agoraChannelName': 'call-30-g', 'token': '007j', 'appId': 'app', 'uid': me, 'expiresInSeconds': 600});
      calls.handleEvent(_groupEvent('INCOMING', 12, {other: 'JOINED', a: 'JOINED', me: 'INVITED'}, caller: other, actor: a));
      expect(calls.incoming!.actorId, a);
      expect(calls.incoming!.isGroup, isTrue);
      await calls.accept();
      expect(calls.active!.group, isTrue);
      calls.handleEvent(_groupEvent('MEDIA_UPGRADED', 12, {other: 'JOINED', a: 'JOINED', me: 'JOINED'}, caller: other, actor: a, callType: 'VIDEO'));
      expect(calls.active!.video, isTrue);
      expect(calls.active!.cameraOn, isFalse, reason: 'everyone turns their own camera on');
    });

    test('speaking and muted people for the tiles', () async {
      await calls.startCall(conversationId: 30, video: false);
      calls.onSpeaking({0, other});
      expect(calls.active!.speaking, {me, other}, reason: 'uid 0 is me');
      await calls.toggleMute();
      calls.onSpeaking({0, other});
      expect(calls.active!.speaking, {other}, reason: 'muted, I am not talking to anyone');
      calls.onRemoteMuted(other, true);
      expect(calls.active!.remoteMutedUids, {other});
      calls.onRemoteLeft(other);
      expect(calls.active!.remoteMutedUids, isEmpty);
    });
  });

  test('grid shape follows the number of people', () {
    expect(callGridShape(1), (columns: 1, rows: 1));
    expect(callGridShape(2), (columns: 1, rows: 2));
    expect(callGridShape(3), (columns: 2, rows: 2));
    expect(callGridShape(4), (columns: 2, rows: 2));
    expect(callGridShape(5), (columns: 2, rows: 3));
    expect(callGridShape(6), (columns: 2, rows: 3));
    expect(callGridShape(7), (columns: 2, rows: 4));
    expect(callGridShape(8), (columns: 2, rows: 4));
  });
}
