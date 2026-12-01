import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/ui/ui.dart';
import '../call/call_screens.dart';
import '../chat/chat_store.dart';
import 'home_page.dart';

/// People tab (UI-GUIDE §4.4): search, "Đang hoạt động (n)" then "Tất cả".
class PeopleTab extends StatefulWidget {
  const PeopleTab({super.key});

  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<PeopleTab> {
  String _query = '';
  Timer? _debounce;
  int? _opening;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = value);
    });
  }

  /// A voice call needs the direct conversation first.
  Future<void> _call(UserSummary user) async {
    setState(() => _opening = user.id);
    try {
      final conv = await context.read<ChatStore>().openDirect(user.id);
      if (mounted) await startCallFlow(context, conversationId: conv.id, calleeId: user.id, video: false);
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  Future<void> _open(UserSummary user) async {
    setState(() => _opening = user.id);
    await openDirectChat(context, user);
    if (mounted) setState(() => _opening = null);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final q = _query.trim().toLowerCase();
    final matches = store.users
        .where((u) => q.isEmpty || u.displayName.toLowerCase().contains(q) || u.username.toLowerCase().contains(q))
        .toList();
    final online = matches.where((u) => store.isOnline(u.id)).toList();

    Widget body;
    if (store.loadingUsers) {
      body = const SkeletonList(avatarSize: 48, rowHeight: 64);
    } else if (store.usersError != null && store.users.isEmpty) {
      body = _scrollable(ErrorState(message: store.usersError, onRetry: store.loadUsers));
    } else if (store.users.isEmpty) {
      body = _scrollable(const EmptyState(
        icon: Icons.group_outlined,
        title: 'Chưa có ai khác',
        message: 'Khi bạn bè đăng ký, họ sẽ xuất hiện ở đây.',
      ));
    } else if (matches.isEmpty) {
      body = _scrollable(EmptyState(
        icon: Icons.person_search_rounded,
        title: 'Không tìm thấy "${_query.trim()}"',
        message: 'Thử tìm bằng tên hiển thị hoặc tên đăng nhập.',
      ));
    } else {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          if (online.isNotEmpty) ...[
            SectionHeader('Đang hoạt động (${online.length})'),
            for (final u in online) _row(store, u),
          ],
          SectionHeader('Tất cả (${matches.length})'),
          for (final u in matches) _row(store, u),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TabHeader(title: 'Mọi người'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.sm),
          child: AppSearchField(hint: 'Tìm theo tên', onChanged: _onSearch),
        ),
        ConnectionBanner(connected: context.read<RealtimeService>().connected),
        Expanded(child: RefreshIndicator(onRefresh: store.loadUsers, child: body)),
      ],
    );
  }

  Widget _row(ChatStore store, UserSummary u) {
    final online = store.isOnline(u.id);
    final c = context.colors;
    return UserTile(
      avatar: AppAvatar(
        name: u.displayName,
        url: u.avatarUrl,
        size: 48,
        online: online,
        ringColor: c.bg,
        onImageError: store.avatarFailed,
      ),
      name: u.displayName,
      status: online ? 'Đang hoạt động' : formatLastSeen(store.lastSeen(u.id)),
      online: online,
      onTap: _opening == null ? () => _open(u) : null,
      trailing: _opening == u.id
          ? const SizedBox(
              width: AppSpacing.touch,
              height: AppSpacing.touch,
              child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIconButton(
                  icon: Icons.call_outlined,
                  tooltip: 'Gọi ${u.displayName}',
                  color: c.primary,
                  size: 22,
                  onPressed: _opening == null ? () => _call(u) : null,
                ),
                AppIconButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  tooltip: 'Nhắn tin cho ${u.displayName}',
                  color: c.primary,
                  size: 22,
                  onPressed: _opening == null ? () => _open(u) : null,
                ),
              ],
            ),
    );
  }

  Widget _scrollable(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: child),
        ),
      );
}
