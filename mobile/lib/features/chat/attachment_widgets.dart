import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import '../file/media_repository.dart';
import 'attachment_sender.dart';
import 'message_cards.dart';

/// A sent picture (UI-GUIDE §4.6): rounded 16, at most 240 wide and 320 tall,
/// natural aspect ratio, skeleton while loading. Tap opens the viewer.
///
/// With [square] it fills a square cell (shared-media grid).
class AttachmentImage extends StatefulWidget {
  const AttachmentImage({super.key, required this.attachment, this.square = false});

  final Attachment attachment;
  final bool square;

  @override
  State<AttachmentImage> createState() => _AttachmentImageState();
}

class _AttachmentImageState extends State<AttachmentImage> {
  Future<String>? _url;
  bool _retried = false;
  bool _broken = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _url ??= context.read<MediaRepository>().downloadUrl(widget.attachment.fileId);
  }

  /// A presigned URL can expire while the chat is open: drop it and try once
  /// with a fresh one before showing the broken state.
  void _onError() {
    if (_retried) {
      if (mounted && !_broken) setState(() => _broken = true);
      return;
    }
    _retried = true;
    final media = context.read<MediaRepository>()..forget(widget.attachment.fileId);
    if (mounted) setState(() => _url = media.downloadUrl(widget.attachment.fileId));
  }

  void _reload() {
    final media = context.read<MediaRepository>()..forget(widget.attachment.fileId);
    setState(() {
      _broken = false;
      _retried = false;
      _url = media.downloadUrl(widget.attachment.fileId);
    });
  }

  void _openViewer() {
    final media = context.read<MediaRepository>();
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ChangeNotifierProvider.value(value: media, child: ImageViewerPage(attachment: widget.attachment)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = context.read<MediaRepository>();
    final radius = widget.square ? AppRadius.smAll : AppRadius.lgAll;

    Widget placeholder({bool broken = false}) => Container(
          width: widget.square ? null : kMessageCardWidth,
          height: widget.square ? null : 180,
          decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: radius),
          alignment: Alignment.center,
          child: broken
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined, size: 28, color: c.textMuted),
                    if (!widget.square) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text('Chạm để tải lại', style: AppText.caption.copyWith(color: c.textSecondary)),
                    ],
                  ],
                )
              : null,
        );

    Widget body;
    if (_broken) {
      body = GestureDetector(onTap: _reload, child: placeholder(broken: true));
    } else {
      body = FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (snap.hasError) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _onError());
            return placeholder();
          }
          if (!snap.hasData) return placeholder();
          return GestureDetector(
            onTap: _openViewer,
            child: ClipRRect(
              borderRadius: radius,
              child: Image(
                image: media.imageFor(snap.data!),
                fit: widget.square ? BoxFit.cover : BoxFit.contain,
                width: widget.square ? double.infinity : null,
                height: widget.square ? double.infinity : null,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, sync) => frame == null && !sync ? placeholder() : child,
                errorBuilder: (_, _, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _onError());
                  return placeholder();
                },
              ),
            ),
          );
        },
      );
    }

    return Semantics(
      image: true,
      label: 'Ảnh ${widget.attachment.originalName}',
      child: widget.square
          ? body
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kMessageCardWidth, maxHeight: 320, minWidth: 96, minHeight: 72),
              child: body,
            ),
    );
  }
}

/// A file card that downloads into the app's folder and opens it in
/// another app, with progress on the card.
class AttachmentFile extends StatelessWidget {
  const AttachmentFile({super.key, required this.attachment, this.width = kMessageCardWidth});

  final Attachment attachment;
  final double? width;

  Future<void> _open(BuildContext context) async {
    final media = context.read<MediaRepository>();
    try {
      final opened = await media.open(attachment);
      if (!opened && context.mounted) {
        AppSnack.show(context, 'Đã tải về, nhưng không có ứng dụng nào mở được tệp này.');
      }
    } catch (e) {
      if (context.mounted) AppSnack.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.select<MediaRepository, double?>((m) => m.progressOf(attachment.fileId));
    return FileCard(
      attachment: attachment,
      width: width,
      progress: progress,
      onDownload: () => _open(context),
    );
  }
}

/// My attachment while it uploads (right side): the local picture (or a
/// file card) with progress and cancel; when it failed, retry or remove.
class PendingAttachmentBubble extends StatelessWidget {
  const PendingAttachmentBubble({super.key, required this.item, required this.onCancel, required this.onRetry});

  final PendingAttachment item;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final failed = item.state == PendingState.failed;
    final progress = item.state == PendingState.sending ? 1.0 : item.progress;

    final Widget content;
    if (item.isImage) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kMessageCardWidth, maxHeight: 320, minWidth: 96, minHeight: 72),
        child: ClipRRect(
          borderRadius: AppRadius.lgAll,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.memory(item.file.bytes, fit: BoxFit.contain, gaplessPlayback: true),
              Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: failed ? 0.55 : 0.35))),
              if (failed)
                _RetryButton(onTap: onRetry)
              else
                SizedBox.square(
                  dimension: 44,
                  child: CircularProgressIndicator(
                    value: progress > 0 && progress < 1 ? progress : null,
                    strokeWidth: 3,
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                  ),
                ),
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: _CancelButton(onTap: onCancel, label: failed ? 'Bỏ ảnh này' : 'Hủy gửi ảnh'),
              ),
            ],
          ),
        ),
      );
    } else {
      final file = Attachment(
        id: item.localId,
        fileId: item.localId,
        originalName: item.file.name,
        mimeType: item.mimeType,
        sizeBytes: item.file.bytes.length,
      );
      content = FileCard(
        attachment: file,
        progress: failed ? null : progress,
        subtitle: failed
            ? Text(
                item.error ?? 'Gửi không thành công',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: c.danger),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (failed)
              AppIconButton(icon: Icons.refresh_rounded, tooltip: 'Thử lại', size: 20, color: c.primary, onPressed: onRetry),
            AppIconButton(
              icon: Icons.close_rounded,
              tooltip: failed ? 'Bỏ tệp này' : 'Hủy gửi tệp',
              size: 20,
              color: c.textSecondary,
              onPressed: onCancel,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          content,
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: failed
                ? GestureDetector(
                    onTap: onRetry,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 14, color: c.danger),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Gửi lỗi · chạm để thử lại',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: c.danger),
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    // All bytes handed over but no answer yet reads as "sending", not "100%".
                    item.state == PendingState.sending || progress >= 1
                        ? 'Đang gửi…'
                        : 'Đang tải lên… ${(progress * 100).round()}%',
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CancelButton extends StatelessWidget {
  const _CancelButton({required this.onTap, required this.label});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: label,
        icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        padding: EdgeInsets.zero,
        onPressed: onTap,
      ),
    );
  }
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: 'Thử lại',
        icon: Icon(Icons.refresh_rounded, color: context.colors.danger),
        onPressed: onTap,
      ),
    );
  }
}

/// Full-screen picture: black background, pinch to zoom and drag, close and
/// download (into the app's folder, then open in the gallery app).
class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({super.key, required this.attachment});

  final Attachment attachment;

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  late final Future<String> _url = context.read<MediaRepository>().downloadUrl(widget.attachment.fileId);
  bool _saving = false;

  Future<void> _download() async {
    final media = context.read<MediaRepository>();
    setState(() => _saving = true);
    try {
      await media.download(widget.attachment);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Đã tải ảnh về máy.'),
          action: SnackBarAction(label: 'Mở', onPressed: () => media.open(widget.attachment)),
        ));
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = context.read<MediaRepository>();
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        systemOverlayStyle: AppTheme.barsOnDark,
        shape: const Border(),
        leading: IconButton(
          tooltip: 'Đóng',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.attachment.originalName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.subtitle.copyWith(color: Colors.white),
        ),
        actions: [
          _saving
              ? const SizedBox(
                  width: AppSpacing.touch,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                  ),
                )
              : IconButton(
                  tooltip: 'Tải về',
                  icon: const Icon(Icons.download_rounded),
                  onPressed: _download,
                ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (snap.hasError) {
            return ErrorState(title: 'Không mở được ảnh', message: friendlyError(snap.error));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          return InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(
              child: Image(
                image: media.imageFor(snap.data!),
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : const Center(child: CircularProgressIndicator(color: Colors.white)),
                errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
              ),
            ),
          );
        },
      ),
    );
  }
}
