import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'call_controller.dart';
import 'call_media.dart';
import 'call_screens.dart';

/// Grid for [people] tiles (UI-GUIDE §4.10): 2 → 1 column × 2 rows,
/// 3–4 → 2×2, 5–6 → 2×3, 7–8 → 2×4.
({int columns, int rows}) callGridShape(int people) {
  if (people <= 1) return (columns: 1, rows: 1);
  if (people == 2) return (columns: 1, rows: 2);
  final rows = ((people.clamp(3, kMaxCallParticipants) + 1) ~/ 2);
  return (columns: 2, rows: rows);
}

/// How a participant's state reads in the participants sheet.
String callParticipantStatus(CallParticipant p) => switch (p.state) {
      'JOINED' => 'Đang trong cuộc gọi',
      'INVITED' => 'Đang gọi…',
      'DECLINED' => 'Đã từ chối',
      'LEFT' => 'Đã rời cuộc gọi',
      'MISSED' => 'Không trả lời',
      _ => '',
    };

/// Group call (UI-GUIDE §4.10): one tile per person in the call or being
/// rung, the speaker outlined, controls at the bottom.
class GroupCallScreen extends StatelessWidget {
  const GroupCallScreen({super.key, required this.call});

  final ActiveCall call;

  @override
  Widget build(BuildContext context) {
    final calls = context.read<CallController>();
    final joined = call.info.present.where((p) => p.joined).length;
    final title = call.title ?? 'Cuộc gọi nhóm';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: callBackground(),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const CallMinimizeButton(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.title.copyWith(color: Colors.white),
                        ),
                        Row(
                          children: [
                            CallStatusText(call: call, style: AppText.bodySmall.copyWith(color: Colors.white70)),
                            Flexible(
                              child: Text(
                                ' · $joined người',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.bodySmall.copyWith(color: Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (call.cameraOn)
                    IconButton(
                      tooltip: 'Đổi camera',
                      icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
                      onPressed: calls.switchCamera,
                    ),
                  IconButton(
                    tooltip: 'Người tham gia',
                    icon: const Icon(Icons.people_alt_rounded, color: Colors.white),
                    onPressed: () => CallParticipantsSheet.show(context),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, AppSpacing.lg),
                  child: CallGrid(call: call, meId: calls.meId),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                child: CallControls(call: call, gap: AppSpacing.lg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Equal tiles in the shape from [callGridShape]; an odd last row is centred.
class CallGrid extends StatelessWidget {
  const CallGrid({super.key, required this.call, required this.meId});

  final ActiveCall call;
  final int? meId;

  @override
  Widget build(BuildContext context) {
    final media = context.read<CallMedia>();
    // Others in the server's order, me last.
    final people = [
      ...call.info.present.where((p) => p.userId != meId),
      ...call.info.present.where((p) => p.userId == meId),
    ];
    final shape = callGridShape(people.length);
    const gap = AppSpacing.sm;

    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - gap * (shape.columns - 1)) / shape.columns;
      final h = (box.maxHeight - gap * (shape.rows - 1)) / shape.rows;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final p in people)
            SizedBox(
              key: ValueKey('call-tile-${p.userId}'),
              // A hair under the exact size so rounding never wraps a row early.
              width: math.max(0, w - 0.01),
              height: math.max(0, h - 0.01),
              child: CallTile(
                participant: p,
                me: p.userId == meId,
                speaking: p.joined && call.speaking.contains(p.userId),
                muted: p.userId == meId ? call.muted : call.remoteMutedUids.contains(p.userId),
                video: p.userId == meId
                    ? (call.cameraOn ? media.localView() : null)
                    : (p.joined && call.remoteVideoUids.contains(p.userId) ? media.remoteView(p.userId) : null),
              ),
            ),
        ],
      );
    });
  }
}

/// One person: their video or avatar, name and mic state in the bottom-left
/// corner, a primary outline while they talk, dimmed with "Đang gọi…" while
/// still being rung.
class CallTile extends StatelessWidget {
  const CallTile({
    super.key,
    required this.participant,
    this.me = false,
    this.speaking = false,
    this.muted = false,
    this.video,
  });

  final CallParticipant participant;
  final bool me;
  final bool speaking;
  final bool muted;
  final Widget? video;

  /// The call screen is always dark; the dark theme's primary reads on it.
  static final _speakingColor = AppColors.dark.primary;

  @override
  Widget build(BuildContext context) {
    final ringing = participant.invited;
    final name = me ? 'Bạn' : participant.displayName;
    final status = ringing ? 'Đang gọi…' : (muted ? 'tắt mic' : null);

    return Semantics(
      label: [name, ?status, if (speaking) 'đang nói'].join(', '),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: speaking ? _speakingColor : Colors.transparent, width: 2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg - 2),
          child: LayoutBuilder(builder: (context, box) {
            // Leave room for the name pill at the bottom.
            final free = box.maxHeight - 36;
            final avatar = math.min(box.maxWidth * 0.45, free * 0.7).clamp(24.0, 96.0);
            final showRinging = ringing && free >= avatar + 24;
            return Stack(
              children: [
                if (video case final v?)
                  Positioned.fill(child: v)
                else
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    bottom: math.min(36, box.maxHeight / 3),
                    child: Center(
                      child: Opacity(
                        opacity: ringing ? 0.5 : 1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppAvatar(
                              name: participant.displayName,
                              url: participant.avatarUrl,
                              size: avatar,
                              ringColor: Colors.transparent,
                            ),
                            if (showRinging) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Đang gọi…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(color: Colors.white),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(color: Colors.black45, borderRadius: AppRadius.pillAll),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (muted && !ringing) ...[
                            const Icon(Icons.mic_off_rounded, size: 14, color: Colors.white),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                          // No room under the avatar: say it here.
                          if (ringing && !showRinging)
                            Flexible(
                              child: Text(
                                ' · Đang gọi…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(color: Colors.white70),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// Everyone the call ever rang, with where they are now; "Thêm người" on top
/// for someone in the call.
class CallParticipantsSheet extends StatelessWidget {
  const CallParticipantsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => const CallParticipantsSheet(),
      );

  static int _rank(CallParticipant p) => switch (p.state) {
        'JOINED' => 0,
        'INVITED' => 1,
        _ => 2,
      };

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<CallController>();
    final call = calls.active;
    final c = context.colors;
    if (call == null) return const SizedBox.shrink();
    final me = calls.meId;
    final people = [...call.info.participants]..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final joined = people.where((p) => p.joined).length;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.sm, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Người tham gia ($joined)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (call.canInvite(me))
                    TextButton.icon(
                      onPressed: call.room <= 0
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              openAddPeople(context, call);
                            },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                      label: const Text('Thêm người'),
                    ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                children: [
                  for (final p in people)
                    UserTile(
                      avatar: Opacity(
                        opacity: p.joined ? 1 : 0.5,
                        child: AppAvatar(name: p.displayName, url: p.avatarUrl, size: 40),
                      ),
                      name: p.userId == me ? '${p.displayName} (Bạn)' : p.displayName,
                      status: callParticipantStatus(p),
                      online: p.joined,
                      trailing: p.joined && (p.userId == me ? call.muted : call.remoteMutedUids.contains(p.userId))
                          ? Padding(
                              padding: const EdgeInsets.only(right: AppSpacing.lg),
                              child: Icon(Icons.mic_off_rounded, size: 20, color: c.textMuted, semanticLabel: 'Tắt mic'),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
