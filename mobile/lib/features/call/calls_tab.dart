import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/realtime.dart';
import '../../shared/ui/ui.dart';
import '../chat/chat_store.dart';
import '../chat/chat_text.dart';
import '../chat/conversation_avatar.dart';
import 'call_api.dart';
import 'call_controller.dart';
import 'call_screens.dart';

/// One row of call history, worded for [meId].
class CallHistoryEntry {
  CallHistoryEntry(this.call, this.meId);

  final CallInfo call;
  final int meId;

  bool get outgoing => call.callerId == meId;

  /// Red: a call to me that I did not pick up.
  bool get missed {
    if (outgoing) return false;
    final mine = call.participant(meId)?.state;
    return call.status == 'MISSED' || call.status == 'CANCELLED' || mine == 'MISSED';
  }

  CallParticipant? get peer => call.other(meId);

  /// "Thoại · 3 phút", "Video · Nhỡ", "Thoại · Không trả lời".
  String get detail {
    final kind = call.video ? 'Video' : 'Thoại';
    final talk = call.talkTime;
    if (call.status == 'ENDED' && talk != null) return '$kind · ${formatCallDuration(talk.inSeconds)}';
    final what = switch (call.status) {
      'MISSED' => outgoing ? 'Không trả lời' : 'Nhỡ',
      'CANCELLED' => outgoing ? 'Đã hủy' : 'Nhỡ',
      'REJECTED' => outgoing ? 'Bị từ chối' : 'Đã từ chối',
      'FAILED' => 'Không thành công',
      'RINGING' || 'ACCEPTED' => 'Đang diễn ra',
      _ => '',
    };
    return what.isEmpty ? kind : '$kind · $what';
  }
}

/// "Hôm nay" / "Hôm qua" / "Trước đó".
String callDayGroup(DateTime t, {DateTime? now}) {
  now ??= DateTime.now();
  if (sameDay(t, now)) return 'Hôm nay';
  if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'Hôm qua';
  return 'Trước đó';
}

/// Calls tab (UI-GUIDE §4.10): history grouped by day, call back on the right.
class CallsTab extends StatefulWidget {
  const CallsTab({super.key});

  @override
  State<CallsTab> createState() => _CallsTabState();
}

class _CallsTabState extends State<CallsTab> {
  List<CallInfo>? _calls;
  String? _error;
  StreamSubscription<dynamic>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    // A new CALL message means a call just finished: refresh the list.
    _sub = context.read<RealtimeService>().messages.where((m) => m.type == 'CALL').listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<CallApi>().history();
      if (mounted) {
        setState(() {
          _calls = list;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.select<CallController, int?>((c) => c.meId) ?? -1;
    final calls = _calls;

    Widget body;
    if (_error != null && calls == null) {
      body = _scrollable(ErrorState(message: _error, onRetry: _load));
    } else if (calls == null) {
      body = const SkeletonList(avatarSize: 48, rowHeight: 64);
    } else if (calls.isEmpty) {
      body = _scrollable(const EmptyState(
        icon: Icons.call_outlined,
        title: 'Chưa có cuộc gọi nào',
        message: 'Gọi thoại hoặc video từ một cuộc trò chuyện, lịch sử sẽ hiện ở đây.',
      ));
    } else {
      final rows = <Widget>[];
      String? group;
      for (final call in calls) {
        final entry = CallHistoryEntry(call, me);
        final label = callDayGroup(call.startedAt ?? DateTime.now());
        if (label != group) {
          group = label;
          rows.add(SectionHeader(label));
        }
        rows.add(_CallRow(entry: entry));
      }
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: rows,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TabHeader(title: 'Cuộc gọi'),
        ConnectionBanner(connected: context.read<RealtimeService>().connected),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: body)),
      ],
    );
  }

  Widget _scrollable(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: child),
        ),
      );
}

class _CallRow extends StatelessWidget {
  const _CallRow({required this.entry});

  final CallHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final call = entry.call;
    final peer = entry.peer;
    final store = context.watch<ChatStore>();
    final conv = store.conversationById(call.conversationId);
    final group = call.isGroup;
    final name = group
        ? (conv?.displayTitle(entry.meId) ?? 'Cuộc gọi nhóm')
        : (peer?.displayName ?? 'Cuộc gọi');
    final time = call.startedAt == null ? '' : DateFormat('HH:mm').format(call.startedAt!);
    final peerId = peer?.userId;
    final Widget avatar = group && conv != null
        ? ConversationAvatar(conversation: conv, size: 48)
        : group
            ? AppGroupAvatar(names: [for (final p in call.participants) if (p.userId != entry.meId) p.displayName], size: 48)
            : AppAvatar(name: name, url: peer?.avatarUrl, size: 48);

    return Semantics(
      label: '${entry.missed ? 'Cuộc gọi nhỡ' : (entry.outgoing ? 'Cuộc gọi đi' : 'Cuộc gọi đến')} $name, ${entry.detail}, $time',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subtitle.copyWith(color: entry.missed ? c.danger : c.textPrimary),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Icon(
                            entry.outgoing ? Icons.call_made_rounded : Icons.call_received_rounded,
                            size: 14,
                            color: entry.missed ? c.danger : c.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              entry.detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.bodySmall.copyWith(color: c.textSecondary),
                            ),
                          ),
                          Text(' · $time', style: AppText.bodySmall.copyWith(color: c.textMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              AppIconButton(
                icon: call.video ? Icons.videocam_outlined : Icons.call_outlined,
                tooltip: call.video ? 'Gọi video lại cho $name' : 'Gọi lại cho $name',
                color: c.primary,
                onPressed: group
                    ? () => conv != null
                        ? callConversation(context, conv, entry.meId, video: call.video)
                        : startCallFlow(context, conversationId: call.conversationId, video: call.video)
                    : peerId == null
                        ? null
                        : () => startCallFlow(context, conversationId: call.conversationId, calleeId: peerId, video: call.video),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
