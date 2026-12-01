import 'package:material_ui/material_ui.dart';

/// Color tokens (UI-GUIDE §2), same identity as the web's `global.css`.
/// Screens read them with `context.colors`, never with `Color(0x...)`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.primaryPressed,
    required this.primarySoft,
    required this.accent,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onPrimary,
    required this.success,
    required this.danger,
    required this.warning,
    required this.warningSoft,
    required this.avatarPalette,
  });

  final Color primary;
  final Color primaryPressed;
  final Color primarySoft;
  final Color accent;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color onPrimary;
  final Color success;
  final Color danger;
  final Color warning;

  /// Light warning tint for the reconnecting banner.
  final Color warningSoft;

  /// Initials backgrounds; all keep white text readable.
  final List<Color> avatarPalette;

  Color get online => success;

  /// Vertical gradient behind call screens.
  static const callGradient = [Color(0xFF2B2A6B), Color(0xFF5B5BD6)];

  static const light = AppColors(
    primary: Color(0xFF5B5BD6),
    primaryPressed: Color(0xFF4B4BC6),
    primarySoft: Color(0xFFEEEEFF),
    accent: Color(0xFF7C5CFC),
    bg: Color(0xFFF7F8FC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F2F7),
    border: Color(0xFFE7E9F1),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF697386),
    textMuted: Color(0xFF98A2B3),
    onPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF22C55E),
    danger: Color(0xFFEF4444),
    warning: Color(0xFFF59E0B),
    warningSoft: Color(0xFFFEF3C7),
    avatarPalette: _avatarLight,
  );

  static const dark = AppColors(
    primary: Color(0xFF7C7CF0),
    primaryPressed: Color(0xFF6A6AE6),
    primarySoft: Color(0xFF25254A),
    accent: Color(0xFF9B82FF),
    bg: Color(0xFF0F1117),
    surface: Color(0xFF171A23),
    surfaceAlt: Color(0xFF1F2330),
    border: Color(0xFF2A2F3D),
    textPrimary: Color(0xFFF3F4F6),
    textSecondary: Color(0xFFA3AAB8),
    textMuted: Color(0xFF6B7280),
    onPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF34D399),
    danger: Color(0xFFF87171),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF3A2E12),
    avatarPalette: _avatarDark,
  );

  static const _avatarLight = [
    Color(0xFF5B5BD6), // primary
    Color(0xFF7C5CFC), // violet
    Color(0xFF0EA5A4), // teal
    Color(0xFF2F80ED), // blue
    Color(0xFFE8618C), // rose
    Color(0xFFE07A2E), // orange
    Color(0xFF16A06A), // green
    Color(0xFF8B5CF6), // purple
  ];

  static const _avatarDark = [
    Color(0xFF5F5FD9),
    Color(0xFF7A5BEA),
    Color(0xFF0E8F8E),
    Color(0xFF2F72D6),
    Color(0xFFD0587F),
    Color(0xFFC96C28),
    Color(0xFF14895B),
    Color(0xFF7C52DC),
  ];

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: l(primary, other.primary),
      primaryPressed: l(primaryPressed, other.primaryPressed),
      primarySoft: l(primarySoft, other.primarySoft),
      accent: l(accent, other.accent),
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceAlt: l(surfaceAlt, other.surfaceAlt),
      border: l(border, other.border),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      onPrimary: l(onPrimary, other.onPrimary),
      success: l(success, other.success),
      danger: l(danger, other.danger),
      warning: l(warning, other.warning),
      warningSoft: l(warningSoft, other.warningSoft),
      avatarPalette: t < 0.5 ? avatarPalette : other.avatarPalette,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>() ?? AppColors.light;
}
