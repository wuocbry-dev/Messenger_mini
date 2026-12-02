import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The "Thông báo" switch in Settings, saved on the device.
///
/// [asked] remembers that the Android 13+ permission prompt was already shown
/// once after sign-in, so the app does not ask on every start.
class NotificationSettings extends ChangeNotifier {
  NotificationSettings({this._enabled = true, this._asked = false});

  static const _enabledKey = 'notifications_enabled';
  static const _askedKey = 'notifications_asked';

  bool _enabled;
  bool _asked;

  bool get enabled => _enabled;
  bool get asked => _asked;

  static Future<NotificationSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return NotificationSettings(
        enabled: prefs.getBool(_enabledKey) ?? true,
        asked: prefs.getBool(_askedKey) ?? false,
      );
    } catch (_) {
      return NotificationSettings();
    }
  }

  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    await _save(_enabledKey, value);
  }

  Future<void> markAsked() async {
    if (_asked) return;
    _asked = true;
    await _save(_askedKey, true);
  }

  Future<void> _save(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      // Not saved: the choice still holds until the app restarts.
    }
  }
}
