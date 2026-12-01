import '../../core/api_client.dart';
import '../../core/models.dart';

/// `/api/v1/calls` (docs/VOICE_CALL.md).
class CallApi {
  CallApi(this._api);

  final ApiClient _api;

  Future<CallInfo> _call(Future<dynamic> res) async => CallInfo.fromJson(await res as Map<String, dynamic>);

  /// 1-to-1: [calleeId] is the other person.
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

  /// Calls still ringing for me (after being offline).
  Future<List<CallInfo>> ringing() async {
    final res = await _api.get('/api/v1/calls/active') as Map<String, dynamic>;
    return ((res['ringing'] as List?) ?? const []).map((e) => CallInfo.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// My call history, newest first.
  Future<List<CallInfo>> history({int page = 0, int size = 50}) async {
    final res = await _api.get('/api/v1/calls?page=$page&size=$size') as Map<String, dynamic>;
    return ((res['calls'] as List?) ?? const []).map((e) => CallInfo.fromJson(e as Map<String, dynamic>)).toList();
  }
}
