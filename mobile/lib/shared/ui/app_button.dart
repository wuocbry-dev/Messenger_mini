import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

enum AppButtonVariant { primary, secondary, text, danger }

/// Button with the app's four looks; `loading` swaps the label for a spinner
/// and blocks taps.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  }) : variant = AppButtonVariant.text;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : variant = AppButtonVariant.danger;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool loading;

  /// Full width (forms) or as wide as the label.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color bg, Color fg) = switch (variant) {
      AppButtonVariant.primary => (c.primary, c.onPrimary),
      AppButtonVariant.secondary => (c.primarySoft, c.primary),
      AppButtonVariant.text => (Colors.transparent, c.primary),
      AppButtonVariant.danger => (c.danger.withValues(alpha: 0.1), c.danger),
    };
    final enabled = onPressed != null && !loading;

    final Widget content = loading
        ? SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: AppSpacing.sm)],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          );

    final style = FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: variant == AppButtonVariant.text ? Colors.transparent : bg.withValues(alpha: 0.45),
      disabledForegroundColor: fg.withValues(alpha: variant == AppButtonVariant.primary ? 0.85 : 0.5),
      minimumSize: Size(expand ? double.infinity : 64, AppSpacing.touch),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      textStyle: AppText.button,
      elevation: 0,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: loading ? '$label, đang xử lý' : null,
      child: FilledButton(onPressed: enabled ? onPressed : null, style: style, child: content),
    );
  }
}

/// Icon button with a 48dp touch target and a Vietnamese tooltip.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.background,
    this.size = 24,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  /// Optional round fill behind the icon.
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: size),
      tooltip: tooltip,
      onPressed: onPressed,
      color: color ?? context.colors.textPrimary,
      style: IconButton.styleFrom(
        backgroundColor: background,
        minimumSize: const Size.square(AppSpacing.touch),
      ),
    );
  }
}
