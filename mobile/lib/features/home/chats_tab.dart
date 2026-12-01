import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/ui/ui.dart';
import '../auth/auth_controller.dart';
import '../chat/chat_store.dart';
import '../chat/conversation_avatar.dart';
import 'home_page.dart';

/// Chats tab (UI-GUIDE §4.3).
class ChatsTab extends StatefulWidget {
  const ChatsTab({super.key, required this.onFindPeople});

  final VoidCallback onFindPeople;

  @override
  State<ChatsTab> createState() => _ChatsTabState();
}

class _ChatsTabState extends State<ChatsTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final me = context.watch<AuthController>().me;
    final q = _query.trim().toLowerCase();
    final conversations = q.isEmpty
        ? store.conversations
        : store.conversations.where((c) => c.displayTitle(store.meId).toLowerCase().contains(q)).toList();
    final active = q.isEmpty ? store.onlineUsers : const <UserSummary>[];

    Widget body;
    if (store.loadingConversations) {
      body = const SkeletonList();
    } else if (store.conversationsError != null && store.conversations.isEmpty) {
      body = _scrollable(ErrorState(message: store.conversationsError, onRetry: store.loadConversations));
    } else if (store.conversations.isEmpty) {
      body = _scrollable(EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Chưa có cuộc trò chuyện',
        message: 'Tìm một người bạn trong tab Mọi người và gửi lời chào.',
        actionLabel: 'Tìm bạn bè',
        onAction: widget.onFindPeople,
      ));
    } else {
      body = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        itemCount: conversations.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            if (active.isNotEmpty) return _ActiveRow(users: active);
            if (conversations.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxl),
                child: EmptyState(icon: Icons.search_off_rounded, title: 'Không tìm thấy "${_query.trim()}"'),
              );
            }
            return const SizedBox(height: AppSpacing.xs);
          }
          return _ConversationRow(conversation: conversations[i - 1]);
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(
          title: 'Đoạn chat',
          leading: me == null ? null : AppAvatar(
                  name: me.displayName,
                  url: me.avatarUrl,
                  size: 32,
                  onImageError: context.read<AuthController>().reloadMe,
                ),
          actions: [
            AppIconButton(icon: Icons.edit_outlined, tooltip: 'Tin nhắn mới', onPressed: widget.onFindPeople),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.sm),
          child: AppSearchField(hint: 'Tìm kiếm', onChanged: (v) => setState(() => _query = v)),
        ),
        ConnectionBanner(connected: context.read<RealtimeService>().connected),
        Expanded(
          child: RefreshIndicator(onRefresh: store.refreshAll, child: body),
        ),
      ],
    );
  }

  /// Keeps pull-to-refresh working on the empty and error states.
  Widget _scrollable(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: child),
        ),
      );
}

/// Horizontal "Đang hoạt động" strip: avatar 56 + first name.
class _ActiveRow extends StatelessWidget {
  const _ActiveRow({required this.users});

  final List<UserSummary> users;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // A scrolling Row (not a fixed-height ListView) so the strip grows with the text size.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, u) in users.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.md),
            Semantics(
              button: true,
              label: 'Nhắn tin cho ${u.displayName}, đang hoạt động',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: AppRadius.mdAll,
                onTap: () => openDirectChat(context, u),
                child: SizedBox(
                  width: 64,
                  child: Column(
                    children: [
                      AppAvatar(
                        name: u.displayName,
                        url: u.avatarUrl,
                        size: 56,
                        online: true,
                        ringColor: c.bg,
                        onImageError: context.read<ChatStore>().avatarFailed,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        shortName(u.displayName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final me = store.meId;
    final c = conversation;
    final last = c.lastMessage;
    final typing = store.typingIn(c.id).isNotEmpty;
    final unread = store.isUnread(c);

    String preview;
    if (typing) {
      preview = 'đang soạn tin…';
    } else if (last == null) {
      preview = 'Chưa có tin nhắn';
    } else if (last.type == 'SYSTEM') {
      preview = last.preview;
    } else if (last.senderId == me) {
      preview = 'Bạn: ${last.preview}';
    } else if (c.isGroup) {
      preview = '${shortName(last.senderDisplayName)}: ${last.preview}';
    } else {
      preview = last.preview;
    }

    // In a direct chat, a tiny avatar of the other person once they read my last message.
    Widget? seen;
    final other = c.isGroup ? null : c.otherMember(me);
    if (other != null && last != null && last.senderId == me && last.readBy(other.userId)) {
      seen = AppAvatar(name: other.displayName, url: other.avatarUrl, size: 16, onImageError: store.avatarFailed);
    }

    return ConversationTile(
      avatar: ConversationAvatar(conversation: c),
      title: c.displayTitle(me),
      preview: preview,
      time: last == null ? null : formatListTime(last.createdAt),
      unread: unread,
      typing: typing,
      seenAvatar: seen,
      onTap: () => openChat(context, c),
    );
  }
}
