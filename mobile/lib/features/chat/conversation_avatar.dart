import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'chat_store.dart';

/// Avatar for a conversation: the other person, or two members for a group.
class ConversationAvatar extends StatelessWidget {
  const ConversationAvatar({super.key, required this.conversation, this.size = 56});

  final Conversation conversation;
  final double size;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ChatStore>();
    final me = store.meId;
    if (conversation.isGroup) {
      final others = conversation.members.where((m) => m.userId != me).toList();
      return AppGroupAvatar(
        names: others.map((m) => m.displayName).toList(),
        urls: others.map((m) => m.avatarUrl).toList(),
        size: size,
        online: others.any((m) => store.isOnline(m.userId)),
        onImageError: store.avatarFailed,
      );
    }
    final other = conversation.otherMember(me);
    return AppAvatar(
      name: conversation.displayTitle(me),
      url: other?.avatarUrl,
      size: size,
      online: other != null && store.isOnline(other.userId),
      onImageError: store.avatarFailed,
    );
  }
}
