import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'app_button.dart';

/// Small upper-case label above a group of rows.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.padding});

  final String title;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: padding ??
            const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, AppSpacing.sm),
        child: Text(
          title.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption.copyWith(color: context.colors.textSecondary, letterSpacing: 0.6),
        ),
      ),
    );
  }
}

/// Primary pill with a count ("99+" above 99).
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.primary, borderRadius: AppRadius.pillAll),
      child: Text(
        count > 99 ? '99+' : '$count',
        maxLines: 1,
        style: AppText.caption.copyWith(color: c.onPrimary, height: 1.2),
      ),
    );
  }
}

/// App mark: a round primary badge with a chat glyph.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c.primary, c.accent],
          ),
        ),
        // Same chat bubble as the launcher icon and the splash screen.
        child: CustomPaint(painter: ChatBubbleMarkPainter(color: c.onPrimary, fraction: 0.52)),
      ),
    );
  }
}

/// The app's mark: a chat bubble with three dots, drawn from the same path
/// as `res/drawable/ic_stat_notify.xml` (24-unit canvas), centered and
/// [fraction] of the box wide.
class ChatBubbleMarkPainter extends CustomPainter {
  const ChatBubbleMarkPainter({required this.color, this.fraction = 0.5});

  final Color color;
  final double fraction;

  static Path bubble() {
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(7, 4)
      ..lineTo(17, 4)
      ..arcToPoint(const Offset(21, 8), radius: const Radius.circular(4))
      ..lineTo(21, 13)
      ..arcToPoint(const Offset(17, 17), radius: const Radius.circular(4))
      ..lineTo(10.5, 17)
      ..lineTo(6.4, 20.2)
      ..cubicTo(5.8, 20.7, 5, 20.3, 5.1, 19.6)
      ..lineTo(5.5, 16.8)
      ..arcToPoint(const Offset(3, 13), radius: const Radius.circular(4))
      ..lineTo(3, 8)
      ..arcToPoint(const Offset(7, 4), radius: const Radius.circular(4))
      ..close();
    for (final x in const [8.0, 12.0, 16.0]) {
      p.addOval(Rect.fromCircle(center: Offset(x, 10.5), radius: 1.25));
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide * fraction / 24;
    canvas
      ..translate(size.width / 2 - 12 * k, size.height / 2 - 12.25 * k)
      ..scale(k)
      ..drawPath(bubble(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(ChatBubbleMarkPainter old) => old.color != color || old.fraction != fraction;
}

/// Centered icon, title, short text and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                child: Icon(icon, size: 32, color: iconColor ?? c.primary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(title, textAlign: TextAlign.center, style: AppText.subtitle.copyWith(color: c.textPrimary)),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppText.bodySmall.copyWith(color: c.textSecondary),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton.secondary(label: actionLabel!, onPressed: onAction, expand: false),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Like [EmptyState] with a warning icon and a "Thử lại" button.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Không tải được dữ liệu',
    this.message,
    this.onRetry,
    this.icon = Icons.cloud_off_rounded,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      iconColor: context.colors.danger,
      title: title,
      message: message,
      actionLabel: onRetry == null ? null : 'Thử lại',
      onAction: onRetry,
    );
  }
}

/// Placeholder rows shaped like the real tiles (round avatar + two bars),
/// with a soft shimmer.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 8, this.avatarSize = 56, this.rowHeight = 72});

  final int count;
  final double avatarSize;
  final double rowHeight;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Vary the bar widths so the list does not look like a grid.
    const widths = [0.55, 0.4, 0.62, 0.48, 0.35, 0.58, 0.44, 0.52];
    return Semantics(
      label: 'Đang tải',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _shimmer,
          builder: (context, _) {
            final color = Color.lerp(c.surfaceAlt, c.border, _shimmer.value)!;
            Widget bar(double w, double h) => Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(color: color, borderRadius: AppRadius.smAll),
                );
            return ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              itemCount: widget.count,
              itemBuilder: (context, i) => SizedBox(
                height: widget.rowHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  child: Row(
                    children: [
                      Container(
                        width: widget.avatarSize,
                        height: widget.avatarSize,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              bar(box.maxWidth * widths[i % widths.length], 12),
                              const SizedBox(height: AppSpacing.sm),
                              bar(box.maxWidth * (widths[(i + 3) % widths.length] + 0.2), 10),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 28dp warning strip, slides in while the realtime connection is down.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.connected});

  final ValueListenable<bool> connected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<bool>(
      valueListenable: connected,
      builder: (context, ok, _) => AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: ok
            ? const SizedBox(width: double.infinity)
            : Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
                  color: c.warningSoft,
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.5, color: c.warning),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          'Đang kết nối lại…',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(color: c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// Big title row at the top of a tab: optional leading avatar, headline, actions.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.leading, this.actions = const []});

  final String title;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.xs, AppSpacing.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.touch),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: AppSpacing.md)],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(color: context.colors.textPrimary),
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
