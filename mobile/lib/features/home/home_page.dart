import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import '../chat/chat_page.dart';
import '../chat/chat_store.dart';
import '../chat/people_picker_page.dart';
import '../call/calls_tab.dart';
import '../settings/settings_tab.dart';
import 'chats_tab.dart';
import 'people_tab.dart';

/// Signed-in shell (UI-GUIDE §4.2): Chats · People · Calls · Settings, each tab with
/// its own header, kept alive in an [IndexedStack].
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late int _tab = widget.initialTab;

  void _go(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final unread = context.select<ChatStore, int>((s) => s.unreadCount);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            ChatsTab(onFindPeople: () => _go(1)),
            const PeopleTab(),
            const CallsTab(),
            const SettingsTab(),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.border))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          destinations: [
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.chat_bubble_rounded),
              ),
              label: 'Đoạn chat',
              tooltip: unread > 0 ? 'Đoạn chat, $unread chưa đọc' : 'Đoạn chat',
            ),
            const NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Mọi người',
            ),
            const NavigationDestination(
              icon: Icon(Icons.call_outlined),
              selectedIcon: Icon(Icons.call_rounded),
              label: 'Cuộc gọi',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Cài đặt',
            ),
          ],
        ),
      ),
    );
  }
}

/// Pushes the chat screen. The ChatStore lives under the auth gate, below
/// the app's Navigator, so the route is handed the store explicitly.
void openChat(BuildContext context, Conversation conversation) {
  final store = context.read<ChatStore>();
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(value: store, child: ChatPage(conversation: conversation)),
  ));
}

/// Picks people for a new group, creates it, and opens its chat.
Future<void> openNewGroup(BuildContext context) async {
  final store = context.read<ChatStore>();
  final navigator = Navigator.of(context);
  final conv = await navigator.push<Conversation>(MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider.value(value: store, child: const PeoplePickerPage.newGroup()),
  ));
  if (conv == null || !context.mounted) return;
  openChat(context, conv);
}

/// Opens (or creates) the direct chat with [user] and pushes it.
Future<void> openDirectChat(BuildContext context, UserSummary user) async {
  try {
    final conv = await context.read<ChatStore>().openDirect(user.id);
    if (context.mounted) openChat(context, conv);
  } catch (e) {
    if (context.mounted) AppSnack.error(context, e);
  }
}
