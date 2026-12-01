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

/// File message: type icon in a soft square, name (shortened in the middle),
/// size, and a download icon (enabled in P4).
class FileCard extends StatelessWidget {
  const FileCard({super.key, required this.attachment, this.onDownload});

  final Attachment attachment;
  final VoidCallback? onDownload;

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
    return Semantics(
      label: 'Tệp ${a.originalName}${a.sizeBytes == null ? '' : ', ${formatBytes(a.sizeBytes!)}'}',
      child: Container(
        width: kMessageCardWidth,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: AppRadius.lgAll),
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
                    // width decides how many characters fit (about 0.55 em each).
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
                    if (a.sizeBytes != null)
                      Text(formatBytes(a.sizeBytes!), style: AppText.caption.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
            ),
            AppIconButton(
              icon: Icons.download_rounded,
              tooltip: 'Tải về',
              size: 20,
              color: c.textSecondary,
              onPressed: onDownload,
            ),
          ],
        ),
      ),
    );
  }
}
