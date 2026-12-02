import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// One row of the Chats tab (UI-GUIDE §4.3): avatar 56 · name + time ·
/// one-line preview + unread dot or "seen" avatar.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.preview,
    this.time,
    this.unread = false,
    this.typing = false,
    this.seenAvatar,
    this.inCall = false,
    this.onTap,
    this.onLongPress,
  });

  final Widget avatar;
  final String title;
  final String preview;
  final String? time;
  final bool unread;

  /// Preview is "đang soạn tin…" in primary italics.
  final bool typing;

  /// Tiny avatar of who has seen my last message (direct chats).
  final Widget? seenAvatar;

  /// A call I can join runs here: small "● Đang gọi" chip by the time.
  final bool inCall;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final previewStyle = typing
        ? AppText.bodySmall.copyWith(color: c.primary, fontStyle: FontStyle.italic)
        : AppText.bodySmall.copyWith(
            color: unread ? c.textPrimary : c.textSecondary,
            fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
          );

    return Semantics(
      button: true,
      label: [title, if (unread) 'có tin chưa đọc', if (inCall) 'đang có cuộc gọi'].join(', '),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.sm),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.subtitle.copyWith(
                                color: c.textPrimary,
                                fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (inCall) ...[
                            const SizedBox(width: AppSpacing.sm),
                            const InCallChip(),
                          ],
                          if (time != null) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              time!,
                              maxLines: 1,
                              style: AppText.caption.copyWith(color: unread ? c.primary : c.textMuted),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: previewStyle),
                          ),
                          if (unread) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                            ),
                          ] else if (seenAvatar != null) ...[
                            const SizedBox(width: AppSpacing.sm),
                            seenAvatar!,
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One person in the People tab (UI-GUIDE §4.4): avatar 48 · name · status · action.
/// "● Đang gọi" in success green on a soft tint.
class InCallChip extends StatelessWidget {
  const InCallChip({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(color: c.success.withValues(alpha: 0.14), borderRadius: AppRadius.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: c.success, shape: BoxShape.circle)),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Đang gọi',
            maxLines: 1,
            style: AppText.caption.copyWith(color: c.success, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class UserTile extends StatelessWidget {
  const UserTile({
    super.key,
    required this.avatar,
    required this.name,
    required this.status,
    this.online = false,
    this.trailing,
    this.onTap,
  });

  final Widget avatar;
  final String name;
  final String status;

  /// Colors the status line green.
  final bool online;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subtitle.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySmall.copyWith(color: online ? c.success : c.textSecondary),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded card grouping settings rows, with thin dividers between them.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: BorderSide(color: c.border)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              // Line up with the row labels (16 padding + 20 icon + 16 gap).
              if (i > 0) Divider(indent: 52, color: c.border),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Row inside a [SettingsGroup]: icon · label · value / chevron.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.chevron = true,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, size: 20, color: c.textSecondary),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(label, style: AppText.body.copyWith(color: c.textPrimary)),
              ),
              if (value != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  fit: FlexFit.tight,
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppText.bodySmall.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
              if (onTap != null && chevron) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A settings line with an on/off switch; tapping anywhere on it toggles.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = onChanged;
    return MergeSemantics(
      child: InkWell(
        onTap: change == null ? null : () => change(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
            child: Row(
              children: [
                Icon(icon, size: 20, color: c.textSecondary),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: AppText.body.copyWith(color: c.textPrimary)),
                      if (subtitle != null)
                        Text(subtitle!, style: AppText.bodySmall.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Switch(value: value, onChanged: change),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
