import 'package:material_ui/material_ui.dart';

/// Type scale (UI-GUIDE §2). Styles carry no color: text inherits
/// `textPrimary` from the theme, and screens add a color token when needed,
/// e.g. `AppText.bodySmall.copyWith(color: context.colors.textSecondary)`.
abstract final class AppText {
  static const family = 'Inter';

  static TextStyle _s(double size, double line, FontWeight weight) => TextStyle(
        fontFamily: family,
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: 0,
      );

  static final TextStyle display = _s(28, 34, FontWeight.w700);
  static final TextStyle headline = _s(22, 28, FontWeight.w700);
  static final TextStyle title = _s(17, 24, FontWeight.w600);
  static final TextStyle subtitle = _s(15, 20, FontWeight.w600);
  static final TextStyle body = _s(15, 22, FontWeight.w400);
  static final TextStyle bodySmall = _s(13, 18, FontWeight.w400);
  static final TextStyle caption = _s(12, 16, FontWeight.w500);
  static final TextStyle button = _s(15, 20, FontWeight.w600);

  /// A lone emoji message (1–3 emoji) drawn without a bubble.
  static final TextStyle emoji = _s(40, 48, FontWeight.w400);
}
