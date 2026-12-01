/// Wording and list helpers for the chat feature, ported from the web client
/// (`frontend/src/features/chat/utils/callMessage.ts`, `conversationName.ts`).
library;

import '../../core/models.dart';

/// How a finished call reads for the person looking at the chat.
class CallMessageText {
  const CallMessageText({required this.title, required this.detail, required this.missed, required this.video});

  /// "Cuộc gọi video", "Cuộc gọi thoại bị nhỡ", "Cuộc gọi nhóm thoại".
  final String title;

  /// "3 phút 12 giây", "Không trả lời", "Đã từ chối"; empty when nothing to add.
  final String detail;

  /// Red: a call this viewer did not pick up.
  final bool missed;
  final bool video;
}

/// "45 giây", "3 phút 12 giây", "1 giờ 5 phút".
String formatCallDuration(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  if (s < 60) return '$s giây';
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final rest = s % 60;
  if (h > 0) return m > 0 ? '$h giờ $m phút' : '$h giờ';
  return rest > 0 ? '$m phút $rest giây' : '$m phút';
}

/// Words a finished call from the point of view of [meId].
CallMessageText describeCallMessage(MessageCall call, int meId) {
  final video = call.video;
  final kind = video ? 'video' : 'thoại';
  final iCalled = call.callerId == meId;
  final name = call.groupCall ? 'Cuộc gọi nhóm $kind' : 'Cuộc gọi $kind';

  switch (call.status) {
    case 'ENDED':
      final parts = <String>[
        if (call.durationSeconds != null) formatCallDuration(call.durationSeconds!),
        if (call.groupCall && call.joinedCount > 2) '${call.joinedCount} người',
      ];
      return CallMessageText(title: name, detail: parts.join(' · '), missed: false, video: video);
    case 'MISSED':
    case 'CANCELLED':
      return iCalled
          ? CallMessageText(
              title: name,
              detail: call.status == 'MISSED' ? 'Không trả lời' : 'Đã hủy',
              missed: false,
              video: video,
            )
          : CallMessageText(title: '$name bị nhỡ', detail: '', missed: true, video: video);
    case 'REJECTED':
      return CallMessageText(title: name, detail: 'Đã từ chối', missed: false, video: video);
    default:
      return CallMessageText(title: name, detail: 'Cuộc gọi không thành công', missed: false, video: video);
  }
}

/// One line for the conversation list.
String callPreview(MessageCall call, int meId) {
  final t = describeCallMessage(call, meId);
  return t.detail.isEmpty ? t.title : '${t.title} · ${t.detail}';
}

/// "An đang soạn tin…", "An và Bình đang soạn tin…", "An và 2 người khác đang soạn tin…".
String typingLabel(List<String> names) {
  if (names.isEmpty) return 'Đang soạn tin…';
  if (names.length == 1) return '${names.first} đang soạn tin…';
  if (names.length == 2) return '${names[0]} và ${names[1]} đang soạn tin…';
  return '${names.first} và ${names.length - 1} người khác đang soạn tin…';
}

/// Last-message line in the conversation list, as seen by [meId].
String messagePreview(ChatMessage msg, Conversation conv, int meId, {String Function(String)? shortName}) {
  if (msg.type == 'SYSTEM') return msg.content ?? '';
  // A call reads the same whoever "sent" it; the wording already says who missed it.
  if (msg.type == 'CALL' && msg.call != null) return callPreview(msg.call!, meId);
  final body = msg.preview;
  if (msg.senderId == meId) return 'Bạn: $body';
  if (conv.isGroup) {
    final name = shortName == null ? msg.senderDisplayName : shortName(msg.senderDisplayName);
    return name.isEmpty ? body : '$name: $body';
  }
  return body;
}

/// Merges [incoming] into [current] (both newest first): one entry per id
/// (a message can arrive over STOMP and again in a page; the server copy
/// wins, it has the latest receipts) and the order `createdAt` desc, then
/// id desc, like the backend.
List<ChatMessage> mergeNewestFirst(List<ChatMessage> current, Iterable<ChatMessage> incoming) {
  final byId = <int, ChatMessage>{for (final m in current) m.id: m};
  for (final m in incoming) {
    byId[m.id] = m;
  }
  return byId.values.toList()
    ..sort((a, b) {
      final t = b.createdAt.compareTo(a.createdAt);
      return t != 0 ? t : b.id.compareTo(a.id);
    });
}
