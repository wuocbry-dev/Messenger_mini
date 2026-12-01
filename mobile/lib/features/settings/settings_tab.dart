import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../shared/ui/ui.dart';
import '../auth/auth_controller.dart';

/// Settings tab (UI-GUIDE §4.9). Rows without a working feature yet
/// (edit profile with photo, change password, notifications) arrive in P2 and P7.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  Future<void> _editName(BuildContext context, String current) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initial: current),
    );
    if (name == null || name.trim() == current.trim() || !context.mounted) return;
    try {
      await context.read<AuthController>().updateDisplayName(name);
      if (context.mounted) AppSnack.show(context, 'Đã đổi tên hiển thị.');
    } catch (e) {
      if (context.mounted) AppSnack.error(context, e);
    }
  }

  void _pickTheme(BuildContext context) {
    final theme = context.read<ThemeController>();
    AppBottomSheet.show(
      context,
      title: 'Giao diện',
      actions: [
        for (final (mode, icon) in const [
          (ThemeMode.system, Icons.brightness_auto_rounded),
          (ThemeMode.light, Icons.light_mode_rounded),
          (ThemeMode.dark, Icons.dark_mode_rounded),
        ])
          AppSheetAction(
            icon: icon,
            label: ThemeController.label(mode),
            selected: theme.mode == mode,
            onTap: () => theme.setMode(mode),
          ),
      ],
    );
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Đăng xuất?',
      message: 'Bạn sẽ cần đăng nhập lại để xem tin nhắn trên máy này.',
      confirmLabel: 'Đăng xuất',
      danger: true,
    );
    if (ok && context.mounted) await context.read<AuthController>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthController>().me;
    final mode = context.watch<ThemeController>().mode;
    if (me == null) return const SizedBox.shrink();
    final c = context.colors;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        const TabHeader(title: 'Cài đặt'),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Material(
            color: c.surface,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll, side: BorderSide(color: c.border)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _editName(context, me.displayName),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    AppAvatar(name: me.displayName, url: me.avatarUrl, size: 72),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.title.copyWith(color: c.textPrimary),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            '@${me.username}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodySmall.copyWith(color: c.textSecondary),
                          ),
                          Text(
                            me.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodySmall.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Tooltip(
                      message: 'Đổi tên hiển thị',
                      child: Icon(Icons.edit_rounded, size: 20, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SectionHeader('Ứng dụng'),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.palette_outlined,
              label: 'Giao diện',
              value: ThemeController.label(mode),
              onTap: () => _pickTheme(context),
            ),
            SettingsRow(icon: Icons.dns_outlined, label: 'Máy chủ', value: Uri.parse(AppConfig.apiUrl).authority),
            const SettingsRow(icon: Icons.info_outline_rounded, label: 'Phiên bản', value: AppConfig.version),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppButton.danger(
            label: 'Đăng xuất',
            icon: Icons.logout_rounded,
            onPressed: () => _logout(context),
          ),
        ),
      ],
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initial});

  final String initial;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đổi tên hiển thị'),
      content: Form(
        key: _form,
        child: AppTextField(
          controller: _controller,
          hint: 'Tên hiển thị',
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tên hiển thị' : null,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      actions: [
        AppButton.text(label: 'Hủy', onPressed: () => Navigator.of(context).pop()),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (_, value, _) => AppButton(
            label: 'Lưu',
            expand: false,
            onPressed: value.text.trim().isEmpty || value.text.trim() == widget.initial.trim() ? null : _save,
          ),
        ),
      ],
    );
  }
}
