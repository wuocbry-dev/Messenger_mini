import '../../core/api_client.dart';
import '../../core/models.dart';

/// `GET /calls/active`.
typedef ActiveCalls = ({List<CallInfo> ringing, List<CallInfo> joinable});

/// `/api/v1/calls` (docs/VOICE_CALL.md).
class CallApi {
  CallApi(this._api);

  final ApiClient _api;

  Future<CallInfo> _call(Future<dynamic> res) async => CallInfo.fromJson(await res as Map<String, dynamic>);

  /// 1-to-1: [calleeId] is the other person. Group chat: leave it null and
  /// every other member is rung.
  Future<CallInfo> start({required int conversationId, int? calleeId, required bool video}) => _call(_api.post(
        '/api/v1/calls',
        {'conversationId': conversationId, 'calleeId': calleeId, 'callType': video ? 'VIDEO' : 'VOICE'},
      ));

  Future<CallInfo> accept(int callId) => _call(_api.post('/api/v1/calls/$callId/accept'));
  Future<CallInfo> reject(int callId) => _call(_api.post('/api/v1/calls/$callId/reject'));
  Future<CallInfo> cancel(int callId) => _call(_api.post('/api/v1/calls/$callId/cancel'));
  Future<CallInfo> end(int callId) => _call(_api.post('/api/v1/calls/$callId/end'));

  /// Turns a voice call into a video call (`MEDIA_UPGRADED` for the others).
  Future<CallInfo> upgradeToVideo(int callId) => _call(_api.post('/api/v1/calls/$callId/video'));

  /// A fresh Agora token for this call. Kept in memory only.
  Future<CallToken> token(int callId) async =>
      CallToken.fromJson(await _api.post('/api/v1/calls/$callId/token') as Map<String, dynamic>);

  /// Joins a call already in progress (a group call I missed, declined or left).
  Future<CallInfo> join(int callId) => _call(_api.post('/api/v1/calls/$callId/join'));

  /// Rings more people (only someone JOINED may). In a 1-to-1 call this
  /// moves the call to a new group chat (`CONVERSATION_CHANGED`).
  Future<CallInfo> invite(int callId, List<int> userIds) =>
      _call(_api.post('/api/v1/calls/$callId/invite', {'userIds': userIds}));

  /// Calls still ringing for me and running calls I can join (after being
  /// offline, and to show "Đang gọi" in the chats).
  Future<ActiveCalls> active() async {
    final res = await _api.get('/api/v1/calls/active') as Map<String, dynamic>;
    List<CallInfo> list(String key) =>
        ((res[key] as List?) ?? const []).map((e) => CallInfo.fromJson(e as Map<String, dynamic>)).toList();
    return (ringing: list('ringing'), joinable: list('joinable'));
  }

  /// My call history, newest first.
  Future<List<CallInfo>> history({int page = 0, int size = 50}) async {
    final res = await _api.get('/api/v1/calls?page=$page&size=$size') as Map<String, dynamic>;
    return ((res['calls'] as List?) ?? const []).map((e) => CallInfo.fromJson(e as Map<String, dynamic>)).toList();
  }
}
