import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'chat_text.dart';

/// Width shared by the cards in a chat (UI-GUIDE §4.6: images up to 240).
const double kMessageCardWidth = 240;

/// A finished call in the timeline (UI-GUIDE §4.6): round icon (red when
/// missed), "Cuộc gọi thoại" / "Cuộc gọi video bị nhỡ", duration or time,
/// and "Gọi lại".
class CallMessageCard extends StatelessWidget {
  const CallMessageCard({super.key, required this.call, required this.meId, required this.time, this.onCallBack});

  final MessageCall call;
  final int meId;
  final DateTime time;

  /// Null keeps the button visible but disabled (calls arrive in P5).
  final VoidCallback? onCallBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = describeCallMessage(call, meId);
    final accent = text.missed ? c.danger : c.primary;
    final icon = text.missed
        ? (text.video ? Icons.missed_video_call_rounded : Icons.phone_missed_rounded)
        : (text.video ? Icons.videocam_rounded : Icons.call_rounded);

    return Semantics(
      label: [text.title, if (text.detail.isNotEmpty) text.detail].join(', '),
      child: Container(
        width: kMessageCardWidth,
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: AppRadius.lgAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
                    child: Icon(icon, size: 20, color: accent),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subtitle.copyWith(color: text.missed ? c.danger : c.textPrimary),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            text.detail.isEmpty ? formatMessageTime(time) : text.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodySmall.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.border),
            TextButton(
              onPressed: onCallBack,
              style: TextButton.styleFrom(
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
                ),
                foregroundColor: c.primary,
                disabledForegroundColor: c.textMuted,
                minimumSize: const Size.fromHeight(44),
              ),
              child: const Text('Gọi lại'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Image message until P4 loads the real picture: a rounded 4:3 frame.
class ImagePlaceholderCard extends StatelessWidget {
  const ImagePlaceholderCard({super.key, this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Ảnh${name == null ? '' : ' $name'}',
      image: true,
      child: Container(
        width: kMessageCardWidth,
        height: 180,
        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: AppRadius.lgAll),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, size: 32, color: c.textMuted),
            const SizedBox(height: AppSpacing.xs),
            Text('Ảnh', style: AppText.caption.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// File message (UI-GUIDE §4.6): type icon in a soft square, name shortened
/// in the middle, size, and a download icon. While downloading, a thin
/// progress bar and a spinner replace the size line and the icon.
class FileCard extends StatelessWidget {
  const FileCard({
    super.key,
    required this.attachment,
    this.onDownload,
    this.progress,
    this.width = kMessageCardWidth,
    this.subtitle,
    this.trailing,
  });

  final Attachment attachment;

  /// Tap on the card or the icon. Null disables both.
  final VoidCallback? onDownload;

  /// 0…1 while downloading (or uploading), otherwise null.
  final double? progress;

  /// Null fills the available width (lists).
  final double? width;

  /// Replaces the size line (e.g. an error).
  final Widget? subtitle;

  /// Replaces the download icon.
  final Widget? trailing;

  static IconData iconFor(String? mimeType, String name) {
    final type = mimeType ?? '';
    final lower = name.toLowerCase();
    if (type == 'application/pdf' || lower.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (type == 'application/zip' || lower.endsWith('.zip')) return Icons.folder_zip_rounded;
    if (type.startsWith('text/') || lower.endsWith('.txt')) return Icons.description_rounded;
    if (type.startsWith('image/')) return Icons.image_rounded;
    return Icons.insert_drive_file_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = attachment;
    final busy = progress != null;
    final size = a.sizeBytes == null ? null : formatBytes(a.sizeBytes!);

    return Semantics(
      button: onDownload != null,
      label: 'Tệp ${a.originalName}${size == null ? '' : ', $size'}${busy ? ', đang tải ${(progress! * 100).round()}%' : ''}',
      child: Material(
        color: c.surfaceAlt,
        borderRadius: AppRadius.lgAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onDownload,
          child: Container(
            width: width,
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.xs, AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: c.primarySoft, borderRadius: AppRadius.smAll),
                  child: Icon(iconFor(a.mimeType, a.originalName), size: 22, color: c.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Shorten in the middle so the extension stays visible; the
                        // width decides how many characters fit (about 0.58 em each).
                        LayoutBuilder(
                          builder: (context, box) {
                            final style = AppText.subtitle.copyWith(color: c.textPrimary);
                            final em = MediaQuery.textScalerOf(context).scale(style.fontSize!);
                            final fits = (box.maxWidth / (em * 0.58)).floor().clamp(8, 60);
                            return Text(
                              middleEllipsis(a.originalName, max: fits),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: style,
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        if (busy)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                            child: ClipRRect(
                              borderRadius: AppRadius.pillAll,
                              child: LinearProgressIndicator(
                                value: progress! > 0 ? progress : null,
                                minHeight: 4,
                                backgroundColor: c.border,
                              ),
                            ),
                          )
                        else if (subtitle != null)
                          subtitle!
                        else if (size != null)
                          Text(size, style: AppText.caption.copyWith(color: c.textSecondary)),
                      ],
                    ),
                  ),
                ),
                trailing ??
                    (busy
                        ? const SizedBox(
                            width: AppSpacing.touch,
                            height: AppSpacing.touch,
                            child: Center(
                              child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                          )
                        : AppIconButton(
                            icon: Icons.download_rounded,
                            tooltip: 'Tải về',
                            size: 20,
                            color: c.textSecondary,
                            onPressed: onDownload,
                          )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
