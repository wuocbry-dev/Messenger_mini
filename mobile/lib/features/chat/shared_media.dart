import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../shared/ui/ui.dart';
import 'attachment_widgets.dart';

/// "Ảnh và file đã chia sẻ" (UI-GUIDE §4.7): Ảnh (3-column square grid) /
/// File (list). Like the web's SharedMediaDrawer it reads the newest 100
/// messages and flattens their attachments, newest first.
class SharedMediaSection extends StatefulWidget {
  const SharedMediaSection({super.key, required this.conversationId});

  final int conversationId;

  /// Same window as the web client.
  static const pageSize = 100;

  @override
  State<SharedMediaSection> createState() => _SharedMediaSectionState();
}

class _SharedMediaSectionState extends State<SharedMediaSection> {
  List<Attachment>? _items;
  String? _error;
  bool _showFiles = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final res = await context
          .read<ApiClient>()
          .get('/api/v1/conversations/${widget.conversationId}/messages?page=0&size=${SharedMediaSection.pageSize}')
          as Map<String, dynamic>;
      final messages = (res['messages'] as List).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>));
      if (mounted) setState(() => _items = [for (final m in messages) ...m.attachments]);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = _items;
    final images = items?.where((a) => a.isImage).toList() ?? const <Attachment>[];
    final files = items?.where((a) => !a.isImage).toList() ?? const <Attachment>[];

    Widget body;
    if (_error != null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: ErrorState(title: 'Không tải được ảnh và file', message: _error, onRetry: _load),
      );
    } else if (items == null) {
      body = _grid(List.generate(6, (_) => DecoratedBox(
            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: AppRadius.smAll),
          )));
    } else if (!_showFiles) {
      body = images.isEmpty
          ? _empty(Icons.photo_library_outlined, 'Chưa có ảnh nào')
          : _grid([for (final a in images) AttachmentImage(key: ValueKey('img-${a.fileId}'), attachment: a, square: true)]);
    } else {
      body = files.isEmpty
          ? _empty(Icons.description_outlined, 'Chưa có file nào')
          : Column(
              children: [
                for (final a in files) ...[
                  AttachmentFile(key: ValueKey('file-${a.fileId}'), attachment: a, width: null),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(items == null ? 'Ảnh' : 'Ảnh (${images.length})')),
              ButtonSegment(value: true, label: Text(items == null ? 'File' : 'File (${files.length})')),
            ],
            selected: {_showFiles},
            onSelectionChanged: (s) => setState(() => _showFiles = s.first),
            style: ButtonStyle(
              textStyle: WidgetStatePropertyAll(AppText.bodySmall.copyWith(fontWeight: FontWeight.w600)),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.selected) ? c.primarySoft : c.surface,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.selected) ? c.primary : c.textSecondary,
              ),
              side: WidgetStatePropertyAll(BorderSide(color: c.border)),
            ),
          ),
        ),
        body,
      ],
    );
  }

  Widget _grid(List<Widget> cells) => GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: AppSpacing.xs,
        crossAxisSpacing: AppSpacing.xs,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: cells,
      );

  Widget _empty(IconData icon, String text) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: c.textMuted),
          const SizedBox(height: AppSpacing.sm),
          Text(text, style: AppText.bodySmall.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}
