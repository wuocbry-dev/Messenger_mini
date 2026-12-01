import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'chat_store.dart';
import 'conversation_avatar.dart';
import 'people_picker_page.dart';

/// Conversation details (UI-GUIDE §4.7): big avatar, name and status, a row
/// of round actions, members (groups) and shared media (P4).
class ConversationInfoPage extends StatefulWidget {
  const ConversationInfoPage({super.key, required this.conversation});

  final Conversation conversation;

  @override
  State<ConversationInfoPage> createState() => _ConversationInfoPageState();
}

class _ConversationInfoPageState extends State<ConversationInfoPage> {
  bool _refreshing = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await context.read<ChatStore>().refreshConversation(widget.conversation.id);
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _addPeople(Conversation conv) async {
    final store = context.read<ChatStore>();
    final updated = await Navigator.of(context).push<Conversation>(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(value: store, child: PeoplePickerPage.addTo(conversation: conv)),
    ));
    if (updated != null && mounted) AppSnack.show(context, 'Đã thêm người vào nhóm.');
  }

  void _showPerson(Member m) {
    final store = context.read<ChatStore>();
    final online = store.isOnline(m.userId);
    AppBottomSheet.show(
      context,
      title: m.displayName,
      actions: [
        AppSheetAction(icon: Icons.alternate_email_rounded, label: m.username, onTap: () {}),
        AppSheetAction(
          icon: online ? Icons.circle : Icons.schedule_rounded,
          label: online ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(m.userId)),
          onTap: () {},
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final c = context.colors;
    final conv = store.conversationById(widget.conversation.id) ?? widget.conversation;
    final me = store.meId;
    final other = conv.isGroup ? null : conv.otherMember(me);
    final members = [...conv.members]..sort((a, b) {
        if (a.userId == me) return -1;
        if (b.userId == me) return 1;
        if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });

    String status;
    Color statusColor = c.textSecondary;
    if (other != null) {
      final online = store.isOnline(other.userId);
      status = online ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(other.userId));
      if (online) statusColor = c.success;
    } else {
      status = '${conv.members.length} thành viên';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông tin'),
        bottom: _refreshing
            ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xl, AppSpacing.screen, AppSpacing.xl),
          children: [
            Center(child: ConversationAvatar(conversation: conv, size: 96)),
            const SizedBox(height: AppSpacing.md),
            Text(
              conv.displayTitle(me),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.title.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(status, textAlign: TextAlign.center, style: AppText.bodySmall.copyWith(color: statusColor)),
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Calls arrive in P5.
                const _RoundAction(icon: Icons.call_rounded, label: 'Gọi thoại'),
                const _RoundAction(icon: Icons.videocam_rounded, label: 'Gọi video'),
                if (conv.isGroup)
                  _RoundAction(icon: Icons.person_add_alt_1_rounded, label: 'Thêm người', onTap: () => _addPeople(conv))
                else if (other != null)
                  _RoundAction(icon: Icons.person_rounded, label: 'Trang cá nhân', onTap: () => _showPerson(other)),
              ],
            ),
            if (conv.isGroup) ...[
              SectionHeader('Thành viên (${members.length})', padding: const EdgeInsets.fromLTRB(0, AppSpacing.xl, 0, AppSpacing.sm)),
              _Card(
                children: [
                  _MemberRow(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                      child: Icon(Icons.person_add_alt_1_rounded, size: 20, color: c.primary),
                    ),
                    title: 'Thêm người',
                    titleColor: c.primary,
                    onTap: () => _addPeople(conv),
                  ),
                  for (final m in members)
                    _MemberRow(
                      leading: AppAvatar(
                        name: m.displayName,
                        url: m.avatarUrl,
                        size: 40,
                        online: m.userId != me && store.isOnline(m.userId),
                        onImageError: store.avatarFailed,
                      ),
                      title: m.userId == me ? '${m.displayName} (Bạn)' : m.displayName,
                      subtitle: m.isOwner
                          ? 'Trưởng nhóm'
                          : (m.userId == me
                              ? '@${m.username}'
                              : (store.isOnline(m.userId) ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(m.userId)))),
                      subtitleColor: m.userId != me && store.isOnline(m.userId) && !m.isOwner ? c.success : null,
                      onTap: m.userId == me ? null : () => _showPerson(m),
                    ),
                ],
              ),
            ],
            SectionHeader('Ảnh và file đã chia sẻ',
                padding: const EdgeInsets.fromLTRB(0, AppSpacing.xl, 0, AppSpacing.sm)),
            _Card(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Icon(Icons.photo_library_outlined, size: 24, color: c.textMuted),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          'Ảnh và file trong cuộc trò chuyện sẽ hiện ở đây.',
                          style: AppText.bodySmall.copyWith(color: c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Round 48 button with a label under it; disabled when [onTap] is null.
class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return SizedBox(
      width: 88,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: enabled ? label : '$label, sắp có',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.mdAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: enabled ? c.primarySoft : c.surfaceAlt, shape: BoxShape.circle),
                  child: Icon(icon, size: 22, color: enabled ? c.primary : c.textMuted),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppText.caption.copyWith(color: enabled ? c.textPrimary : c.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: BorderSide(color: c.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.leading,
    required this.title,
    this.subtitle,
    this.titleColor,
    this.subtitleColor,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final Color? subtitleColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
          child: Row(
            children: [
              leading,
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subtitle.copyWith(color: titleColor ?? c.textPrimary),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodySmall.copyWith(color: subtitleColor ?? c.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
