import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/api_client.dart';

/// A file stored in R2, as returned by `POST /api/v1/files`.
class UploadedFile {
  const UploadedFile({
    required this.fileId,
    required this.objectKey,
    required this.originalName,
    required this.mimeType,
    required this.sizeBytes,
  });

  final int fileId;

  /// What the app keeps and sends back (avatar, attachments). Never the URL.
  final String objectKey;
  final String originalName;
  final String mimeType;
  final int sizeBytes;
}

/// Thrown when the caller cancels an upload in progress.
class UploadCancelled implements Exception {
  const UploadCancelled();

  @override
  String toString() => 'Upload cancelled';
}

/// Direct-to-R2 upload (docs/STORAGE.md):
/// 1. `POST /api/v1/files` with the metadata → presigned PUT URL + object key;
/// 2. `PUT` the bytes to that URL with the same `Content-Type` and **no**
///    `Authorization` header (the URL itself is the credential).
class UploadService {
  UploadService(this._api, {http.Client? client}) : _http = client ?? http.Client();

  final ApiClient _api;
  final http.Client _http;

  /// `FileService.MAX_FILE_SIZE_BYTES` on the backend.
  static const maxBytes = 50 * 1024 * 1024;

  /// `UploadFileRequest.ALLOWED_MIME_TYPES` on the backend.
  static const allowedMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/gif',
    'image/webp',
    'application/pdf',
    'text/plain',
    'application/zip',
  };

  static const _byExtension = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'pdf': 'application/pdf',
    'txt': 'text/plain',
    'zip': 'application/zip',
  };

  static const _chunkSize = 64 * 1024;
  static const _putTimeout = Duration(minutes: 5);

  /// MIME type from the file name, or null when the extension is unknown.
  static String? mimeTypeFor(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return null;
    return _byExtension[fileName.substring(dot + 1).toLowerCase()];
  }

  /// Rejects what the backend would reject, before any request is sent.
  static void validate(String? mimeType, int sizeBytes) {
    if (mimeType == null || !allowedMimeTypes.contains(mimeType.toLowerCase())) {
      throw ApiException(415, 'Unsupported type: $mimeType', code: 'UNSUPPORTED_MIME_TYPE');
    }
    if (sizeBytes > maxBytes) {
      throw ApiException(413, 'File too large: $sizeBytes bytes', code: 'FILE_TOO_LARGE');
    }
  }

  /// Uploads [bytes] and returns the stored file. [onProgress] gets 0…1 as
  /// the body is streamed.
  Future<UploadedFile> upload({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final type = (mimeType ?? mimeTypeFor(fileName))?.toLowerCase();
    validate(type, bytes.length);

    final prepared = await _api.post('/api/v1/files', {
      'originalName': fileName,
      'mimeType': type,
      'sizeBytes': bytes.length,
      'checksumSha256': null,
    }) as Map<String, dynamic>;
    if (isCancelled?.call() ?? false) throw const UploadCancelled();

    final request = http.StreamedRequest('PUT', Uri.parse(prepared['uploadUrl'] as String))
      ..headers['Content-Type'] = type!
      ..contentLength = bytes.length;

    onProgress?.call(0);
    final http.StreamedResponse response;
    try {
      final sending = _http.send(request);
      for (var start = 0; start < bytes.length; start += _chunkSize) {
        if (isCancelled?.call() ?? false) {
          // Closing the body early aborts the PUT; nothing is attached.
          unawaited(request.sink.close());
          sending.ignore();
          throw const UploadCancelled();
        }
        final end = math.min(start + _chunkSize, bytes.length);
        request.sink.add(Uint8List.sublistView(bytes, start, end));
        onProgress?.call(end / bytes.length);
        // Let the client drain the chunk before the next one.
        await Future<void>.delayed(Duration.zero);
      }
      unawaited(request.sink.close());
      response = await sending.timeout(_putTimeout);
      await response.stream.drain<void>();
    } on UploadCancelled {
      rethrow;
    } on TimeoutException {
      throw ApiException(0, 'Upload timed out', code: 'UPLOAD_FAILED');
    } catch (_) {
      throw ApiException(0, 'Upload failed: network');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, 'Upload failed (${response.statusCode})', code: 'UPLOAD_FAILED');
    }
    onProgress?.call(1);

    return UploadedFile(
      fileId: (prepared['fileId'] as num).toInt(),
      objectKey: prepared['objectKey'] as String,
      originalName: prepared['originalName'] as String? ?? fileName,
      mimeType: prepared['mimeType'] as String? ?? type,
      sizeBytes: (prepared['sizeBytes'] as num?)?.toInt() ?? bytes.length,
    );
  }
}
