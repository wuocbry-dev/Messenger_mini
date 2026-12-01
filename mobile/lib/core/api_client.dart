import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.status, this.message, {this.code});

  /// HTTP status, or 0 when the server could not be reached.
  final int status;
  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// REST client for `/api/v1`: adds the bearer token, refreshes it once on a
/// 401, and keeps both tokens in the platform's secure storage.
class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  static const _accessKey = 'accessToken';
  static const _refreshKey = 'refreshToken';
  static const _timeout = Duration(seconds: 15);

  final http.Client _http;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshing;

  /// Called when the refresh token is rejected and the user must sign in again.
  void Function()? onSessionExpired;

  String? get accessToken => _accessToken;
  bool get hasSession => _refreshToken != null;

  Future<void> loadSession() async {
    _accessToken = await _storage.read(key: _accessKey);
    _refreshToken = await _storage.read(key: _refreshKey);
  }

  /// Stores the tokens from an `AuthResponse` and returns its `user` object.
  Future<Map<String, dynamic>> saveSession(Map<String, dynamic> auth) async {
    _accessToken = auth['accessToken'] as String?;
    _refreshToken = auth['refreshToken'] as String?;
    await _storage.write(key: _accessKey, value: _accessToken);
    await _storage.write(key: _refreshKey, value: _refreshToken);
    return auth['user'] as Map<String, dynamic>;
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  String? get refreshToken => _refreshToken;

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body);
  Future<dynamic> patch(String path, [Object? body]) => _send('PATCH', path, body: body);

  /// Unauthenticated call (auth endpoints).
  Future<dynamic> postPublic(String path, Object? body) =>
      _send('POST', path, body: body, authenticated: false);

  /// Refreshes the access token if it expires within a minute. Used before
  /// opening the WebSocket, whose CONNECT frame carries the token once.
  Future<void> ensureFreshToken() async {
    final exp = _tokenExpiry(_accessToken);
    if (exp == null || exp.isBefore(DateTime.now().add(const Duration(minutes: 1)))) {
      await refresh();
    }
  }

  /// Rotates the token pair. Concurrent callers share one request.
  Future<bool> refresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final token = _refreshToken;
    if (token == null) return false;
    try {
      final res = await _http
          .post(_uri('/api/v1/auth/refresh'),
              headers: _headers(null), body: jsonEncode({'refreshToken': token}))
          .timeout(_timeout);
      if (res.statusCode == 200) {
        await saveSession(_decode(res) as Map<String, dynamic>);
        return true;
      }
      if (res.statusCode == 400 || res.statusCode == 401) {
        await clearSession();
        onSessionExpired?.call();
      }
      return false;
    } catch (_) {
      // Network trouble: keep the session and try again later.
      return false;
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
    bool retry = true,
  }) async {
    final request = http.Request(method, _uri(path))
      ..headers.addAll(_headers(authenticated ? _accessToken : null));
    if (body != null) request.body = jsonEncode(body);

    final http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(request).timeout(_timeout));
    } on TimeoutException {
      throw ApiException(0, 'Máy chủ không phản hồi. Kiểm tra backend đã chạy chưa.');
    } catch (_) {
      throw ApiException(0, 'Không kết nối được máy chủ (${AppConfig.apiUrl}).');
    }

    if (res.statusCode == 401 && authenticated && retry && _refreshToken != null) {
      if (await refresh()) {
        return _send(method, path, body: body, authenticated: authenticated, retry: false);
      }
    }

    if (res.statusCode >= 400) {
      String message = 'Lỗi ${res.statusCode}';
      String? code;
      try {
        final err = _decode(res);
        if (err is Map<String, dynamic>) {
          message = (err['message'] as String?) ?? message;
          code = err['code'] as String?;
        }
      } catch (_) {}
      throw ApiException(res.statusCode, message, code: code);
    }
    return _decode(res);
  }

  Uri _uri(String path) => Uri.parse('${AppConfig.apiUrl}$path');

  Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  dynamic _decode(http.Response res) {
    if (res.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  static DateTime? _tokenExpiry(String? jwt) {
    if (jwt == null) return null;
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return null;
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = (payload as Map<String, dynamic>)['exp'];
      return exp is num ? DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000) : null;
    } catch (_) {
      return null;
    }
  }
}
