import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../shared/errors.dart';
import '../file/upload_service.dart';
import '../user/image_source_picker.dart';
import 'attachment_picker.dart';

enum PendingState { uploading, sending, failed }

/// An attachment on its way: shown as a temporary bubble with progress,
/// cancel, and retry until the real message arrives.
class PendingAttachment {
  PendingAttachment({required this.localId, required this.file, required this.mimeType, required this.createdAt});

  /// Negative, so it never clashes with a server id.
  final int localId;
  final PickedImage file;
  final String mimeType;
  final DateTime createdAt;

  PendingState state = PendingState.uploading;
  double progress = 0;
  String? error;

  /// Known once the upload finished; a retry then only re-sends the message.
  int? fileId;
  bool cancelled = false;

  String get type => attachmentTypeFor(mimeType);
  bool get isImage => type == 'IMAGE';
}

/// Uploads attachments for one conversation and sends them as IMAGE / FILE
/// messages (`POST /conversations/{id}/attachments`).
class AttachmentSender extends ChangeNotifier {
  AttachmentSender({required this.api, required this.uploads, required this.conversationId, this.onSent});

  final ApiClient api;
  final UploadService uploads;
  final int conversationId;

  /// The message the server created (the same one also arrives over STOMP).
  final void Function(ChatMessage message)? onSent;

  final List<PendingAttachment> _pending = [];
  int _nextId = -1;
  bool _disposed = false;

  /// Newest first, like the message list.
  List<PendingAttachment> get pending => List.unmodifiable(_pending.reversed);

  /// Checks type and size, then starts the upload. Throws [ApiException]
  /// (UNSUPPORTED_MIME_TYPE / FILE_TOO_LARGE) before showing anything.
  PendingAttachment send(PickedImage file) {
    final mime = (file.mimeType ?? UploadService.mimeTypeFor(file.name))?.toLowerCase();
    UploadService.validate(mime, file.bytes.length);
    final p = PendingAttachment(localId: _nextId--, file: file, mimeType: mime!, createdAt: DateTime.now());
    _pending.add(p);
    _notify();
    _run(p);
    return p;
  }

  void retry(PendingAttachment p) {
    if (p.state != PendingState.failed) return;
    p
      ..state = p.fileId == null ? PendingState.uploading : PendingState.sending
      ..error = null
      ..progress = p.fileId == null ? 0 : 1;
    _notify();
    _run(p);
  }

  /// Stops an upload (or drops a failed one). Nothing is sent afterwards.
  void cancel(PendingAttachment p) {
    p.cancelled = true;
    _pending.remove(p);
    _notify();
  }

  /// A message arrived over STOMP: drop the temporary bubble it replaces.
  void onIncoming(ChatMessage msg) {
    final ids = msg.attachments.map((a) => a.fileId).toSet();
    if (ids.isEmpty) return;
    final before = _pending.length;
    _pending.removeWhere((p) => p.fileId != null && ids.contains(p.fileId));
    if (_pending.length != before) _notify();
  }

  Future<void> _run(PendingAttachment p) async {
    try {
      if (p.fileId == null) {
        final uploaded = await uploads.upload(
          fileName: p.file.name,
          bytes: p.file.bytes,
          mimeType: p.mimeType,
          isCancelled: () => p.cancelled || _disposed,
          onProgress: (v) {
            p.progress = v;
            _notify();
          },
        );
        p.fileId = uploaded.fileId;
      }
      if (p.cancelled) return;
      p.state = PendingState.sending;
      _notify();
      final res = await api.post('/api/v1/conversations/$conversationId/attachments', {
        'conversationId': conversationId,
        'fileId': p.fileId,
        'type': p.type,
      });
      _pending.remove(p);
      _notify();
      if (!p.cancelled && res is Map<String, dynamic>) onSent?.call(ChatMessage.fromJson(res));
    } on UploadCancelled {
      // Already removed by cancel().
    } catch (e) {
      if (p.cancelled) return;
      p
        ..state = PendingState.failed
        ..error = friendlyError(e);
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final p in _pending) {
      p.cancelled = true;
    }
    super.dispose();
  }
}
