import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/realtime.dart';
import 'package:messenger_mini/features/auth/auth_controller.dart';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _auth(String access, String refresh) => {
      'accessToken': access,
      'refreshToken': refresh,
      'user': {'id': 1, 'username': 'me', 'email': 'me@x.vn', 'displayName': 'Me'},
    };

/// Records every request and answers `/users/me` and `/auth/refresh` from the
/// given handlers.
class _Backend {
  _Backend({required this.me, required this.refresh});

  http.Response Function(http.Request req, int call) me;
  http.Response Function(http.Request req) refresh;

  final meCalls = <http.Request>[];
  final refreshCalls = <http.Request>[];

  late final client = MockClient((req) async {
    switch (req.url.path) {
      case '/api/v1/users/me':
        meCalls.add(req);
        return me(req, meCalls.length);
      case '/api/v1/auth/refresh':
        refreshCalls.add(req);
        return refresh(req);
    }
    return _json(404, {'message': 'not found'});
  });
}

const _user = {'id': 1, 'username': 'me', 'email': 'me@x.vn', 'displayName': 'Me'};

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'accessToken': 'old-access',
      'refreshToken': 'old-refresh',
    });
  });

  test('401 refreshes the token and retries the request once with the new token', () async {
    final backend = _Backend(
      me: (req, call) => call == 1 ? _json(401, {'message': 'expired'}) : _json(200, _user),
      refresh: (_) => _json(200, _auth('new-access', 'new-refresh')),
    );
    final api = ApiClient(client: backend.client);
    await api.loadSession();

    final res = await api.get('/api/v1/users/me') as Map<String, dynamic>;

    expect(res['username'], 'me');
    expect(backend.refreshCalls, hasLength(1));
    expect(jsonDecode(backend.refreshCalls.single.body), {'refreshToken': 'old-refresh'});
    expect(backend.meCalls, hasLength(2));
    expect(backend.meCalls[0].headers['Authorization'], 'Bearer old-access');
    expect(backend.meCalls[1].headers['Authorization'], 'Bearer new-access');
    expect(api.accessToken, 'new-access');
    expect(api.refreshToken, 'new-refresh');
    expect(await const FlutterSecureStorage().read(key: 'refreshToken'), 'new-refresh');
  });

  test('a second 401 after a successful refresh is not retried again', () async {
    final backend = _Backend(
      me: (_, _) => _json(401, {'message': 'still unauthorized'}),
      refresh: (_) => _json(200, _auth('new-access', 'new-refresh')),
    );
    final api = ApiClient(client: backend.client);
    await api.loadSession();

    await expectLater(
      api.get('/api/v1/users/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(backend.meCalls, hasLength(2));
    expect(backend.refreshCalls, hasLength(1));
  });

  test('concurrent 401s share a single refresh request', () async {
    final backend = _Backend(
      me: (req, _) => req.headers['Authorization'] == 'Bearer new-access'
          ? _json(200, _user)
          : _json(401, {'message': 'expired'}),
      refresh: (_) => _json(200, _auth('new-access', 'new-refresh')),
    );
    final api = ApiClient(client: backend.client);
    await api.loadSession();

    await Future.wait([api.get('/api/v1/users/me'), api.get('/api/v1/users/me')]);

    expect(backend.refreshCalls, hasLength(1));
    expect(backend.meCalls, hasLength(4));
  });

  test('a rejected refresh token clears the session and signs the user out', () async {
    var expired = 0;
    final backend = _Backend(
      me: (_, _) => _json(401, {'message': 'expired'}),
      refresh: (_) => _json(401, {'message': 'invalid refresh token'}),
    );
    final api = ApiClient(client: backend.client)..onSessionExpired = () => expired++;
    await api.loadSession();

    await expectLater(
      api.get('/api/v1/users/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(backend.meCalls, hasLength(1), reason: 'no retry when the refresh fails');
    expect(backend.refreshCalls, hasLength(1));
    expect(expired, 1);
    expect(api.hasSession, isFalse);
    expect(api.accessToken, isNull);
    expect(await const FlutterSecureStorage().read(key: 'refreshToken'), isNull);
  });

  test('a network error during refresh keeps the session', () async {
    var expired = 0;
    final backend = _Backend(
      me: (_, _) => _json(401, {'message': 'expired'}),
      refresh: (_) => throw http.ClientException('offline'),
    );
    final api = ApiClient(client: backend.client)..onSessionExpired = () => expired++;
    await api.loadSession();

    await expectLater(api.get('/api/v1/users/me'), throwsA(isA<ApiException>()));
    expect(expired, 0);
    expect(api.hasSession, isTrue);
  });

  test('AuthController goes to signedOut when the refresh token is rejected', () async {
    final backend = _Backend(
      me: (_, call) => call == 1 ? _json(200, _user) : _json(401, {'message': 'expired'}),
      refresh: (_) => _json(401, {'message': 'invalid refresh token'}),
    );
    final api = ApiClient(client: backend.client);
    final realtime = RealtimeService(api);
    final auth = AuthController(api, realtime);
    await api.loadSession();
    // Pretend the session was restored without opening the WebSocket.
    auth.status = AuthStatus.signedIn;

    await expectLater(api.get('/api/v1/users/me'), completes);
    await expectLater(api.get('/api/v1/users/me'), throwsA(isA<ApiException>()));

    expect(auth.status, AuthStatus.signedOut);
    expect(auth.me, isNull);
    expect(realtime.connected.value, isFalse);
  });
}
