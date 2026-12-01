import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'attachment_widgets.dart';
import 'message_cards.dart';

/// Where a message sits in its run of consecutive messages from one sender
/// (UI-GUIDE §4.5). Runs break on another sender, a gap of 2 minutes or more,
/// or a day chip (new day or a gap of 30 minutes or more).
class MessageLayout {
  const MessageLayout({required this.showDayChip, required this.firstInGroup, required this.lastInGroup});

  final bool showDayChip;
  final bool firstInGroup;
  final bool lastInGroup;

  static const groupGap = Duration(minutes: 2);
  static const chipGap = Duration(minutes: 30);

  static bool _chipBetween(ChatMessage older, ChatMessage newer) =>
      !sameDay(older.createdAt, newer.createdAt) || newer.createdAt.difference(older.createdAt) >= chipGap;

  static bool _grouped(ChatMessage older, ChatMessage newer) =>
      older.senderId == newer.senderId &&
      older.type != 'SYSTEM' &&
      newer.type != 'SYSTEM' &&
      newer.createdAt.difference(older.createdAt).abs() < groupGap &&
      !_chipBetween(older, newer);

  factory MessageLayout.of(ChatMessage msg, {ChatMessage? older, ChatMessage? newer}) => MessageLayout(
        showDayChip: older == null || _chipBetween(older, msg),
        firstInGroup: older == null || !_grouped(older, msg),
        lastInGroup: newer == null || !_grouped(msg, newer),
      );
}

/// One message: bubble (or big emoji, or a centered system line), the
/// sender's avatar on the last bubble of a run, and optional time / status.
class MessageRow extends StatelessWidget {
  const MessageRow({
    super.key,
    required this.message,
    required this.mine,
    required this.layout,
    this.isGroup = false,
    this.senderAvatarUrl,
    this.showTime = false,
    this.status,
    this.onTap,
    this.onAvatarError,
    this.meId,
    this.onCallBack,
  });

  final ChatMessage message;
  final bool mine;

  /// "Gọi lại" on CALL cards; null keeps it disabled.
  final VoidCallback? onCallBack;

  /// Viewer, for wording CALL messages ("bị nhỡ" vs "Không trả lời").
  final int? meId;
  final MessageLayout layout;
  final bool isGroup;
  final String? senderAvatarUrl;
  final bool showTime;

  /// "Đã gửi" / "Đã nhận" / "Đã xem" under my newest message.
  final String? status;
  final VoidCallback? onTap;

  /// The sender's avatar URL expired; reload it.
  final VoidCallback? onAvatarError;

  static const _avatarSize = 28.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final msg = message;

    if (msg.type == 'SYSTEM') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.xl),
        child: Text(
          msg.preview,
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: c.textSecondary),
        ),
      );
    }

    final maxWidth = MediaQuery.sizeOf(context).width * 0.75;
    final bubble = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: _content(context),
      ),
    );

    final below = <Widget>[
      if (showTime)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            formatMessageTime(msg.createdAt),
            style: AppText.caption.copyWith(color: c.textMuted),
          ),
        ),
      if (status != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(status!, style: AppText.caption.copyWith(color: c.textSecondary)),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                status!.startsWith('Đã xem') ? Icons.done_all_rounded : Icons.done_rounded,
                size: 14,
                color: status!.startsWith('Đã xem') ? c.primary : c.textMuted,
              ),
            ],
          ),
        ),
    ];

    if (mine) {
      return Padding(
        padding: EdgeInsets.only(bottom: layout.lastInGroup ? AppSpacing.md : AppSpacing.xxs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [bubble, ...below]),
      );
    }

    // Others: name over the first bubble, avatar level with the last bubble,
    // time / status lines under the bubble (not under the avatar).
    const indent = _avatarSize + AppSpacing.sm;
    return Padding(
      padding: EdgeInsets.only(bottom: layout.lastInGroup ? AppSpacing.md : AppSpacing.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isGroup && layout.firstInGroup)
            Padding(
              padding: const EdgeInsets.only(left: indent + AppSpacing.md, bottom: AppSpacing.xxs),
              child: Text(
                msg.senderDisplayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: c.avatarPalette[AppAvatar.colorIndex(msg.senderDisplayName, c.avatarPalette.length)],
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: _avatarSize,
                child: layout.lastInGroup
                    ? AppAvatar(
                        name: msg.senderDisplayName,
                        url: senderAvatarUrl,
                        size: _avatarSize,
                        onImageError: onAvatarError,
                      )
                    : null,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: bubble),
            ],
          ),
          if (below.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: indent),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: below),
            ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    final msg = message;

    if (msg.type == 'CALL' && msg.call != null) {
      return CallMessageCard(call: msg.call!, meId: meId ?? -1, time: msg.createdAt, onCallBack: onCallBack);
    }
    if (msg.type == 'IMAGE' || msg.type == 'FILE') {
      final caption = msg.content?.trim();
      final cards = <Widget>[
        if (msg.attachments.isEmpty)
          msg.type == 'IMAGE'
              ? const ImagePlaceholderCard()
              : FileCard(attachment: Attachment(id: 0, fileId: 0, originalName: 'Tệp đính kèm')),
        for (final a in msg.attachments) a.isImage ? AttachmentImage(attachment: a) : AttachmentFile(attachment: a),
      ];
      return Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.xxs),
            cards[i],
          ],
          if (caption != null && caption.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            _bubble(context, caption),
          ],
        ],
      );
    }
    if (msg.type == 'TEXT' && isEmojiOnly(msg.content)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Text(msg.content!.trim(), style: AppText.emoji),
      );
    }

    return _bubble(context, msg.content ?? '');
  }

  Widget _bubble(BuildContext context, String text) {
    final c = context.colors;
    const big = Radius.circular(AppRadius.xl);
    const small = Radius.circular(AppRadius.bubbleInner);
    final radius = mine
        ? BorderRadius.only(
            topLeft: big,
            bottomLeft: big,
            topRight: layout.firstInGroup ? big : small,
            bottomRight: layout.lastInGroup ? big : small,
          )
        : BorderRadius.only(
            topRight: big,
            bottomRight: big,
            topLeft: layout.firstInGroup ? big : small,
            bottomLeft: layout.lastInGroup ? big : small,
          );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(color: mine ? c.primary : c.surfaceAlt, borderRadius: radius),
      child: Text(text, style: AppText.body.copyWith(color: mine ? c.onPrimary : c.textPrimary)),
    );
  }
}

/// Centered date / time pill between runs.
class DayChip extends StatelessWidget {
  const DayChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: AppRadius.pillAll),
          child: Text(label, style: AppText.caption.copyWith(color: c.textSecondary)),
        ),
      ),
    );
  }
}

/// Someone's avatar and a bubble with three bouncing dots.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key, required this.name, this.avatarUrl, this.onAvatarError});

  final String name;
  final String? avatarUrl;
  final VoidCallback? onAvatarError;

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _dots =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      label: '${widget.name} đang soạn tin',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppAvatar(name: widget.name, url: widget.avatarUrl, size: 28, onImageError: widget.onAvatarError),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: AppRadius.xlAll),
                child: AnimatedBuilder(
                  animation: _dots,
                  builder: (context, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.xs),
                        Transform.translate(
                          offset: Offset(0, -3 * _bounce(_dots.value - i * 0.18)),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: c.textMuted, shape: BoxShape.circle),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 0 → 1 → 0 over the first half of the cycle, still for the rest.
  static double _bounce(double t) {
    final x = t % 1.0;
    if (x > 0.5) return 0;
    return Curves.easeInOut.transform(1 - (x * 4 - 1).abs());
  }
}

/// Fade in and rise 8dp, for messages that arrive live.
class AppearIn extends StatelessWidget {
  const AppearIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child),
      ),
    );
  }
}

/// Bottom bar: multi-line pill input (up to 5 lines) and a round send button
/// that is enabled only when there is text.
class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.onSend,
    this.onChanged,
    this.background,
    this.onAttach,
  });

  final TextEditingController controller;
  final VoidCallback onSend;

  /// The [+] button; hidden when null.
  final VoidCallback? onAttach;
  final ValueChanged<String>? onChanged;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background ?? c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(onAttach == null ? AppSpacing.md : AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (onAttach != null)
                AppIconButton(
                  icon: Icons.add_circle_rounded,
                  tooltip: 'Đính kèm',
                  color: c.primary,
                  onPressed: onAttach,
                ),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  onChanged: onChanged,
                  style: AppText.body.copyWith(color: c.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Nhắn tin…',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 11),
                    border: OutlineInputBorder(borderRadius: AppRadius.xlAll, borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: AppRadius.xlAll, borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: AppRadius.xlAll, borderSide: BorderSide.none),
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final enabled = value.text.trim().isNotEmpty;
                  return Semantics(
                    button: true,
                    enabled: enabled,
                    label: 'Gửi',
                    excludeSemantics: true,
                    child: Tooltip(
                      message: 'Gửi',
                      child: SizedBox.square(
                        dimension: AppSpacing.touch,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: enabled ? c.primary : c.surfaceAlt,
                              shape: BoxShape.circle,
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              shape: const CircleBorder(),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: enabled ? onSend : null,
                                child: Icon(
                                  Icons.send_rounded,
                                  size: 20,
                                  color: enabled ? c.onPrimary : c.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bubble-shaped placeholders while the first page loads.
class MessagesSkeleton extends StatelessWidget {
  const MessagesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // (mine, width fraction) from the bottom up.
    const rows = [(true, 0.45), (false, 0.6), (false, 0.35), (true, 0.55), (false, 0.5), (true, 0.3)];
    return Semantics(
      label: 'Đang tải tin nhắn',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            reverse: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              for (final (mine, w) in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
                    children: [
                      if (!mine) ...[
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: c.surfaceAlt, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Container(
                        width: box.maxWidth * w,
                        height: 38,
                        decoration: BoxDecoration(
                          color: mine ? c.primarySoft : c.surfaceAlt,
                          borderRadius: AppRadius.xlAll,
                        ),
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
