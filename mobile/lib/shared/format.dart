import 'package:intl/intl.dart';

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Time shown in the conversation list: 14:05, T3, 12/11.
String formatListTime(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  if (sameDay(t, now)) return DateFormat('HH:mm').format(t);
  if (now.difference(t).inDays < 7) {
    const days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return days[t.weekday - 1];
  }
  return DateFormat('dd/MM').format(t);
}

/// Chip between groups of messages: "Hôm nay 14:02", "Hôm qua 09:10", "T3 20:15", "12/11/2026 08:00".
String formatDayTime(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  final time = DateFormat('HH:mm').format(t);
  if (sameDay(t, now)) return 'Hôm nay $time';
  if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'Hôm qua $time';
  if (now.difference(t).inDays < 7) {
    const days = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'Chủ nhật'];
    return '${days[t.weekday - 1]} $time';
  }
  return '${DateFormat('dd/MM/yyyy').format(t)} $time';
}

/// Time under a tapped bubble.
String formatMessageTime(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  final time = DateFormat('HH:mm').format(t);
  return sameDay(t, now) ? time : '$time · ${DateFormat('dd/MM/yyyy').format(t)}';
}

/// "Hoạt động 5 phút trước".
String formatLastSeen(DateTime? t, {DateTime? now}) {
  if (t == null) return 'Không hoạt động';
  now ??= DateTime.now();
  final diff = now.difference(t);
  if (diff.inMinutes < 1) return 'Hoạt động vừa xong';
  if (diff.inMinutes < 60) return 'Hoạt động ${diff.inMinutes} phút trước';
  if (diff.inHours < 24) return 'Hoạt động ${diff.inHours} giờ trước';
  if (diff.inDays < 7) return 'Hoạt động ${diff.inDays} ngày trước';
  return 'Hoạt động ${DateFormat('dd/MM').format(t)}';
}

/// First name for the compact "active now" row: "Nguyễn Văn An" → "An".
String shortName(String displayName) {
  final parts = displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? '' : parts.last;
}

/// Messages of 1–3 emoji (and nothing else) are drawn large without a bubble.
bool isEmojiOnly(String? text) {
  if (text == null) return false;
  final t = text.replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty) return false;
  return _emojiOnly.hasMatch(t);
}

// One emoji: a flag (two regional indicators) or a pictograph with optional
// variation selector / skin tone, joined to more pictographs by ZWJ.
// The lint checks without the `unicode` flag, so it rejects \p{...}; the
// pattern is covered by test/format_test.dart.
final _emojiOnly = RegExp(
  // ignore: valid_regexps
  r'^(?:\p{Regional_Indicator}{2}|\p{Extended_Pictographic}(?:️|\p{Emoji_Modifier})*(?:‍\p{Extended_Pictographic}(?:️|\p{Emoji_Modifier})*)*){1,3}$',
  unicode: true,
);
