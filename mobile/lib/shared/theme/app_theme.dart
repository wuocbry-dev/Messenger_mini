import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_spacing.dart';
import 'app_text.dart';

/// Material 3 themes built only from the tokens.
abstract final class AppTheme {
  static ThemeData light() => _build(AppColors.light, Brightness.light);

  /// Status and navigation bars drawn over the app (edge to edge): clear
  /// backgrounds and icons that contrast with a [brightness] background.
  static SystemUiOverlayStyle systemBars(Brightness brightness) {
    final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: brightness,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// Light icons whatever the theme, over call screens and the photo viewer.
  static final barsOnDark = systemBars(Brightness.dark);
  static ThemeData dark() => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primarySoft,
      onPrimaryContainer: c.primary,
      secondary: c.accent,
      onSecondary: c.onPrimary,
      secondaryContainer: c.primarySoft,
      onSecondaryContainer: c.textPrimary,
      tertiary: c.success,
      onTertiary: c.onPrimary,
      error: c.danger,
      onError: c.onPrimary,
      errorContainer: c.danger.withValues(alpha: 0.12),
      onErrorContainer: c.danger,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surfaceAlt,
      surfaceContainerHigh: c.surfaceAlt,
      surfaceContainerHighest: c.surfaceAlt,
      outline: c.border,
      outlineVariant: c.border,
      inverseSurface: c.textPrimary,
      onInverseSurface: c.surface,
      inversePrimary: c.primarySoft,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    );

    final textTheme = TextTheme(
      displaySmall: AppText.display,
      headlineSmall: AppText.headline,
      titleLarge: AppText.title,
      titleMedium: AppText.subtitle,
      titleSmall: AppText.subtitle,
      bodyLarge: AppText.body,
      bodyMedium: AppText.body,
      bodySmall: AppText.bodySmall,
      labelLarge: AppText.button,
      labelMedium: AppText.caption,
      labelSmall: AppText.caption,
    ).apply(bodyColor: c.textPrimary, displayColor: c.textPrimary, fontFamily: AppText.family);

    const buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.mdAll);
    const buttonSize = Size(64, AppSpacing.touch);
    final overlay = systemBars(brightness);

    OutlineInputBorder inputBorder(Color color, double width) => OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: width == 0 ? BorderSide.none : BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppText.family,
      textTheme: textTheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      dividerColor: c.border,
      splashFactory: InkSparkle.splashFactory,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title.copyWith(color: c.textPrimary),
        systemOverlayStyle: overlay,
        shape: Border(bottom: BorderSide(color: c.border)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: c.surface,
        indicatorColor: c.primarySoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => AppText.caption.copyWith(
              color: states.contains(WidgetState.selected) ? c.primary : c.textSecondary,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 24,
              color: states.contains(WidgetState.selected) ? c.primary : c.textSecondary,
            )),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceAlt,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
        hintStyle: AppText.body.copyWith(color: c.textMuted),
        labelStyle: AppText.body.copyWith(color: c.textSecondary),
        helperStyle: AppText.caption.copyWith(color: c.textSecondary),
        errorStyle: AppText.caption.copyWith(color: c.danger),
        prefixIconColor: c.textSecondary,
        suffixIconColor: c.textSecondary,
        border: inputBorder(c.border, 0),
        enabledBorder: inputBorder(c.border, 0),
        disabledBorder: inputBorder(c.border, 0),
        focusedBorder: inputBorder(c.primary, 1.5),
        errorBorder: inputBorder(c.danger, 1),
        focusedErrorBorder: inputBorder(c.danger, 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: AppText.button,
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          disabledBackgroundColor: c.primary.withValues(alpha: 0.4),
          disabledForegroundColor: c.onPrimary.withValues(alpha: 0.8),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, AppSpacing.touch),
          shape: buttonShape,
          textStyle: AppText.button,
          foregroundColor: c.primary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: AppText.button,
          foregroundColor: c.primary,
          side: BorderSide(color: c.border),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSpacing.touch),
          foregroundColor: c.textPrimary,
        ),
      ),
      iconTheme: IconThemeData(color: c.textPrimary, size: 24),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.textPrimary,
        contentTextStyle: AppText.bodySmall.copyWith(color: c.surface),
        actionTextColor: c.primarySoft,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        insetPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        elevation: 2,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.surface,
        showDragHandle: true,
        dragHandleColor: c.border,
        dragHandleSize: const Size(36, 4),
        elevation: 4,
        modalElevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        titleTextStyle: AppText.title.copyWith(color: c.textPrimary),
        contentTextStyle: AppText.body.copyWith(color: c.textSecondary),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: c.textSecondary,
        textColor: c.textPrimary,
        titleTextStyle: AppText.subtitle.copyWith(color: c.textPrimary),
        subtitleTextStyle: AppText.bodySmall.copyWith(color: c.textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        minVerticalPadding: AppSpacing.sm,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, refreshBackgroundColor: c.surface),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.primary,
        textColor: c.onPrimary,
        textStyle: AppText.caption,
      ),
      // Off: muted thumb on the input fill with a visible outline, so the
      // switch still reads as a control on a white card.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.onPrimary : c.textMuted),
        trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.primary : c.surfaceAlt),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? Colors.transparent : c.textMuted),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.textMuted,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: c.textPrimary, borderRadius: AppRadius.smAll),
        textStyle: AppText.caption.copyWith(color: c.surface),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.primary,
        selectionColor: c.primary.withValues(alpha: 0.25),
        selectionHandleColor: c.primary,
      ),
    );
  }
}
