import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/widgets.dart';
import '../auth/auth_controller.dart';
import '../chat/chat_page.dart';
import '../chat/chat_store.dart';

/// Signed-in shell: Chats, People and Profile tabs.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    const titles = ['Đoạn chat', 'Mọi người', 'Cá nhân'];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_tab])),
      body: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: context.read<RealtimeService>().connected,
            builder: (_, ok, _) => ok ? const SizedBox.shrink() : const OfflineBar(),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _ConversationsTab(onNewChat: () => setState(() => _tab = 1)),
                const _PeopleTab(),
                const _ProfileTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Đoạn chat'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Mọi người'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Cá nhân'),
        ],
      ),
    );
  }
}

void openChat(BuildContext context, Conversation conversation) {
  // The ChatStore lives under the auth gate, below the app's Navigator, so a
  // pushed route has to be handed the store explicitly.
  final store = context.read<ChatStore>();
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(value: store, child: ChatPage(conversation: conversation)),
  ));
}

class _ConversationsTab extends StatelessWidget {
  const _ConversationsTab({required this.onNewChat});

  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final me = store.meId;

    Widget body;
    if (store.loadingConversations) {
      body = const Center(child: CircularProgressIndicator());
    } else if (store.conversationsError != null && store.conversations.isEmpty) {
      body = InfoState(icon: Icons.cloud_off, text: store.conversationsError!, onRetry: store.loadConversations);
    } else if (store.conversations.isEmpty) {
      body = ListView(children: const [
        SizedBox(height: 80),
        InfoState(icon: Icons.chat_bubble_outline, text: 'Chưa có cuộc trò chuyện nào.\nVào tab "Mọi người" để bắt đầu.'),
      ]);
    } else {
      body = ListView.builder(
        itemCount: store.conversations.length,
        itemBuilder: (context, i) {
          final c = store.conversations[i];
          final other = c.isGroup ? null : c.otherMember(me);
          final title = c.displayTitle(me);
          final unread = store.isUnread(c);
          final typing = store.typingIn(c.id).isNotEmpty;
          final last = c.lastMessage;
          String preview;
          if (typing) {
            preview = 'Đang soạn tin…';
          } else if (last == null) {
            preview = 'Chưa có tin nhắn';
          } else if (last.senderId == me) {
            preview = 'Bạn: ${last.preview}';
          } else if (c.isGroup) {
            preview = '${last.senderDisplayName}: ${last.preview}';
          } else {
            preview = last.preview;
          }
          final strong = TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.normal);

          return ListTile(
            leading: Avatar(
              name: title,
              url: other?.avatarUrl,
              online: other != null && store.isOnline(other.userId),
            ),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: strong),
            subtitle: Text(
              preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: strong.copyWith(
                fontStyle: typing ? FontStyle.italic : FontStyle.normal,
                color: unread ? Theme.of(context).colorScheme.onSurface : null,
              ),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (last != null) Text(formatListTime(last.createdAt), style: Theme.of(context).textTheme.bodySmall),
                if (unread) ...[
                  const SizedBox(height: 4),
                  const CircleAvatar(radius: 5, backgroundColor: kBrandColor),
                ],
              ],
            ),
            onTap: () => openChat(context, c),
          );
        },
      );
    }

    return Scaffold(
      body: RefreshIndicator(onRefresh: store.refreshAll, child: body),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Tin nhắn mới',
        onPressed: onNewChat,
        child: const Icon(Icons.edit_outlined),
      ),
    );
  }
}

class _PeopleTab extends StatefulWidget {
  const _PeopleTab();

  @override
  State<_PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<_PeopleTab> {
  String _query = '';
  int? _opening;

  Future<void> _open(UserSummary user) async {
    setState(() => _opening = user.id);
    try {
      final conv = await context.read<ChatStore>().openDirect(user.id);
      if (mounted) openChat(context, conv);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final q = _query.trim().toLowerCase();
    final users = store.users
        .where((u) => q.isEmpty || u.displayName.toLowerCase().contains(q) || u.username.toLowerCase().contains(q))
        .toList()
      // Online people first, like an active-now list.
      ..sort((a, b) {
        final oa = store.isOnline(a.id), ob = store.isOnline(b.id);
        if (oa != ob) return oa ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });

    Widget list;
    if (store.loadingUsers) {
      list = const Center(child: CircularProgressIndicator());
    } else if (store.usersError != null && store.users.isEmpty) {
      list = InfoState(icon: Icons.cloud_off, text: store.usersError!, onRetry: store.loadUsers);
    } else if (users.isEmpty) {
      list = ListView(children: [
        const SizedBox(height: 80),
        InfoState(icon: Icons.person_search, text: q.isEmpty ? 'Chưa có người dùng nào khác.' : 'Không tìm thấy "$_query".'),
      ]);
    } else {
      list = ListView.builder(
        itemCount: users.length,
        itemBuilder: (context, i) {
          final u = users[i];
          final online = store.isOnline(u.id);
          return ListTile(
            leading: Avatar(name: u.displayName, url: u.avatarUrl, online: online),
            title: Text(u.displayName),
            subtitle: Text(online ? 'Đang hoạt động' : '@${u.username}'),
            trailing: _opening == u.id
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chat_bubble_outline),
            onTap: _opening == null ? () => _open(u) : null,
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: SearchBar(
            hintText: 'Tìm theo tên',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(child: RefreshIndicator(onRefresh: store.loadUsers, child: list)),
      ],
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  Future<void> _editName(BuildContext context, String current) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi tên hiển thị'),
        content: TextField(controller: controller, autofocus: true, maxLength: 100),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Lưu')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || name.trim() == current || !context.mounted) return;
    try {
      await context.read<AuthController>().updateDisplayName(name);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final me = auth.me;
    if (me == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      children: [
        Center(child: Avatar(name: me.displayName, url: me.avatarUrl, size: 96)),
        const SizedBox(height: 12),
        Text(me.displayName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        Text('@${me.username}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 24),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Tên hiển thị'),
          subtitle: Text(me.displayName),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editName(context, me.displayName),
        ),
        ListTile(leading: const Icon(Icons.email_outlined), title: const Text('Email'), subtitle: Text(me.email)),
        ListTile(leading: const Icon(Icons.dns_outlined), title: const Text('Máy chủ'), subtitle: Text(AppConfig.apiUrl)),
        const Divider(),
        ListTile(
          leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
          title: Text('Đăng xuất', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          onTap: () => context.read<AuthController>().logout(),
        ),
      ],
    );
  }
}
