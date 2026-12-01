import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light / dark / follow-system choice, kept in shared preferences.
class ThemeController extends ChangeNotifier {
  ThemeController({ThemeMode initial = ThemeMode.system}) : _mode = initial;

  static const _key = 'themeMode';

  ThemeMode _mode;
  ThemeMode get mode => _mode;

  /// Reads the saved choice; falls back to the system setting.
  static Future<ThemeController> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return ThemeController(initial: _parse(prefs.getString(_key)));
    } catch (_) {
      return ThemeController();
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // The choice still applies for this session.
    }
  }

  static ThemeMode _parse(String? value) =>
      ThemeMode.values.firstWhere((m) => m.name == value, orElse: () => ThemeMode.system);

  static String label(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Sáng',
        ThemeMode.dark => 'Tối',
        ThemeMode.system => 'Theo hệ thống',
      };
}
