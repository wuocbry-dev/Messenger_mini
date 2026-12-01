import 'package:material_ui/material_ui.dart';

import '../errors.dart';
import '../theme/theme.dart';
import 'app_button.dart';

/// One row of an [AppBottomSheet].
class AppSheetAction {
  const AppSheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  /// Shows a check mark (for single-choice lists).
  final bool selected;
}

/// Modal sheet with a drag handle, a title and a list of actions.
abstract final class AppBottomSheet {
  static Future<void> show(
    BuildContext context, {
    String? title,
    required List<AppSheetAction> actions,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
                    child: Text(title, style: AppText.title.copyWith(color: c.textPrimary)),
                  ),
                for (final a in actions)
                  ListTile(
                    minTileHeight: 52,
                    leading: Icon(a.icon, color: a.danger ? c.danger : c.textSecondary),
                    title: Text(
                      a.label,
                      style: AppText.body.copyWith(color: a.danger ? c.danger : c.textPrimary),
                    ),
                    trailing: a.selected ? Icon(Icons.check_rounded, color: c.primary) : null,
                    selected: a.selected,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      a.onTap();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Title, description, Cancel and a confirm button. Resolves to true on confirm.
class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    this.message,
    required this.confirmLabel,
    this.cancelLabel = 'Hủy',
    this.danger = false,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String cancelLabel;
  final bool danger;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    String? message,
    required String confirmLabel,
    bool danger = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(title: title, message: message, confirmLabel: confirmLabel, danger: danger),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message!),
      actionsPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      actions: [
        AppButton.text(label: cancelLabel, onPressed: () => Navigator.of(context).pop(false)),
        danger
            ? AppButton.danger(
                label: confirmLabel, expand: false, onPressed: () => Navigator.of(context).pop(true))
            : AppButton(label: confirmLabel, expand: false, onPressed: () => Navigator.of(context).pop(true)),
      ],
    );
  }
}

/// Floating snackbar with a plain Vietnamese sentence.
abstract final class AppSnack {
  static void show(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Shows [friendlyError] for any exception.
  static void error(BuildContext context, Object error) => show(context, friendlyError(error));
}
