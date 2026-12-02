import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../shared/ui/ui.dart';
import '../auth/auth_controller.dart';
import '../auth/password_pages.dart';
import '../notification/local_notifier.dart';
import '../notification/notification_settings.dart';
import '../user/edit_profile_page.dart';

/// Settings tab (UI-GUIDE §4.9).
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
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

  /// Turning notifications on asks for the Android 13+ permission first.
  Future<void> _setNotifications(BuildContext context, bool on) async {
    final settings = context.read<NotificationSettings>();
    if (!on) {
      await settings.setEnabled(false);
      return;
    }
    final allowed = await context.read<AppNotifier>().requestPermission();
    if (allowed) {
      await settings.setEnabled(true);
    } else if (context.mounted) {
      AppSnack.show(context, 'Hãy cho phép Messenger Mini gửi thông báo trong Cài đặt của điện thoại.');
    }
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
    final notificationsOn = context.watch<NotificationSettings>().enabled;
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
              onTap: () => _open(context, const EditProfilePage()),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    AppAvatar(
                      name: me.displayName,
                      url: me.avatarUrl,
                      size: 72,
                      onImageError: context.read<AuthController>().reloadMe,
                    ),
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
                    Icon(Icons.chevron_right_rounded, size: 24, color: c.textMuted),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SectionHeader('Tài khoản'),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.person_outline_rounded,
              label: 'Sửa hồ sơ',
              onTap: () => _open(context, const EditProfilePage()),
            ),
            SettingsRow(
              icon: Icons.lock_outline_rounded,
              label: 'Đổi mật khẩu',
              onTap: () => _open(context, ForgotPasswordPage(initialEmail: me.email, changingPassword: true)),
            ),
          ],
        ),
        const SectionHeader('Ứng dụng'),
        SettingsGroup(
          children: [
            SettingsSwitchRow(
              icon: Icons.notifications_none_rounded,
              label: 'Thông báo',
              subtitle: 'Tin nhắn, cuộc gọi khi chạy nền',
              value: notificationsOn,
              onChanged: (on) => _setNotifications(context, on),
            ),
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
