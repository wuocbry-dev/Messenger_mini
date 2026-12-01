import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';

enum AuthStatus { loading, offline, signedOut, signedIn }

/// Session state: who is signed in, plus login, register, logout and profile.
class AuthController extends ChangeNotifier {
  AuthController(this._api, this._realtime) {
    _api.onSessionExpired = _onSessionExpired;
  }

  final ApiClient _api;
  final RealtimeService _realtime;

  AuthStatus status = AuthStatus.loading;
  AppUser? me;
  String? offlineMessage;

  /// Restores a saved session on app start.
  Future<void> init() async {
    status = AuthStatus.loading;
    notifyListeners();
    await _api.loadSession();
    if (!_api.hasSession) {
      _set(AuthStatus.signedOut);
      return;
    }
    try {
      await _loadMe();
    } on ApiException catch (e) {
      if (e.status == 0) {
        // Keep the saved session; the server is just unreachable right now.
        offlineMessage = e.message;
        _set(AuthStatus.offline);
      } else {
        await _api.clearSession();
        _set(AuthStatus.signedOut);
      }
    }
  }

  Future<void> login(String usernameOrEmail, String password) async {
    final res = await _api.postPublic('/api/v1/auth/login', {
      'usernameOrEmail': usernameOrEmail.trim(),
      'password': password,
    });
    await _startSession(res as Map<String, dynamic>);
  }

  Future<void> register({
    required String username,
    required String email,
    required String displayName,
    required String password,
  }) async {
    final res = await _api.postPublic('/api/v1/auth/register', {
      'username': username.trim(),
      'email': email.trim(),
      'displayName': displayName.trim(),
      'password': password,
    });
    await _startSession(res as Map<String, dynamic>);
  }

  Future<void> logout() async {
    final token = _api.refreshToken;
    if (token != null) {
      try {
        await _api.postPublic('/api/v1/auth/logout', {'refreshToken': token});
      } catch (_) {
        // Signing out locally still works when the server is unreachable.
      }
    }
    _realtime.disconnect();
    await _api.clearSession();
    me = null;
    _set(AuthStatus.signedOut);
  }

  /// Asks the backend to email a reset link. The backend answers 202 whether
  /// or not the email exists, so the UI must stay neutral.
  Future<void> requestPasswordReset(String email) async {
    await _api.postPublic('/api/v1/auth/password/forgot', {'email': email.trim()});
  }

  /// Sets a new password with the token from the reset email. The backend
  /// also revokes every refresh token of that account.
  Future<void> resetPassword({required String token, required String newPassword}) async {
    await _api.postPublic('/api/v1/auth/password/reset', {'token': token, 'newPassword': newPassword});
  }

  /// Signs out on this device only (after a password reset the server has
  /// already revoked the session).
  Future<void> signOutLocally() async {
    _realtime.disconnect();
    await _api.clearSession();
    me = null;
    _set(AuthStatus.signedOut);
  }

  /// `PATCH /users/me/profile`. [avatarObjectKey]: the current key to keep
  /// the photo, a new key to change it, or `""` to remove it.
  Future<void> updateProfile({required String displayName, required String avatarObjectKey}) async {
    final res = await _api.patch('/api/v1/users/me/profile', {
      'displayName': displayName.trim(),
      'avatarObjectKey': avatarObjectKey,
    });
    me = AppUser.fromJson(res as Map<String, dynamic>);
    notifyListeners();
  }

  DateTime? _lastReload;

  /// Fetches the user again, e.g. when the short-lived avatar URL expired.
  /// At most once a minute.
  Future<void> reloadMe() async {
    final now = DateTime.now();
    if (status != AuthStatus.signedIn) return;
    if (_lastReload != null && now.difference(_lastReload!) < const Duration(minutes: 1)) return;
    _lastReload = now;
    try {
      final res = await _api.get('/api/v1/users/me');
      me = AppUser.fromJson(res as Map<String, dynamic>);
      notifyListeners();
    } catch (_) {
      // Keep the initials; try again on the next failure after the cooldown.
    }
  }

  Future<void> _startSession(Map<String, dynamic> auth) async {
    final user = await _api.saveSession(auth);
    me = AppUser.fromJson(user);
    _realtime.connect();
    _set(AuthStatus.signedIn);
  }

  Future<void> _loadMe() async {
    final res = await _api.get('/api/v1/users/me');
    me = AppUser.fromJson(res as Map<String, dynamic>);
    _realtime.connect();
    _set(AuthStatus.signedIn);
  }

  void _onSessionExpired() {
    _realtime.disconnect();
    me = null;
    _set(AuthStatus.signedOut);
  }

  void _set(AuthStatus s) {
    status = s;
    notifyListeners();
  }
}

/// The reset email holds a link like `https://app/reset-password?token=abc`.
/// Accepts that link or the bare token and returns the token.
String parseResetToken(String input) {
  final text = input.trim();
  final match = RegExp(r'[?&]token=([^&#\s]+)').firstMatch(text);
  if (match != null) return Uri.decodeQueryComponent(match.group(1)!);
  return text;
}
