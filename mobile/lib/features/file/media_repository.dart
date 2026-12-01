import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';

/// Opens a downloaded file in another app.
abstract class FileOpener {
  /// False when no app can open it.
  Future<bool> open(String path, {String? mimeType});
}

class ExternalFileOpener implements FileOpener {
  const ExternalFileOpener();

  @override
  Future<bool> open(String path, {String? mimeType}) async {
    final result = await OpenFilex.open(path, type: mimeType);
    return result.type == ResultType.done;
  }
}

class _CachedUrl {
  _CachedUrl(this.url, this.expiresAt);

  final String url;
  final DateTime expiresAt;
}

/// Viewing attachments (docs/STORAGE.md): presigned download URLs from
/// `GET /api/v1/files/{fileId}/download`, cached in memory only until shortly
/// before they expire; downloads into the app's own folder; opening them in
/// another app.
///
/// URLs are never written to disk.
class MediaRepository extends ChangeNotifier {
  MediaRepository(
    this._api, {
    http.Client? client,
    DateTime Function()? now,
    this.opener = const ExternalFileOpener(),
    Future<Directory> Function()? directory,
  })  : _http = client ?? http.Client(),
        _now = now ?? DateTime.now,
        _directory = directory ?? getApplicationDocumentsDirectory;

  final ApiClient _api;
  final http.Client _http;
  final DateTime Function() _now;
  /// Opens downloads in another app (replaceable in tests).
  FileOpener opener;
  final Future<Directory> Function() _directory;

  /// Refresh this long before the backend's expiry, so a URL handed out is
  /// still valid while the image loads.
  static const safetyMargin = Duration(seconds: 30);

  final Map<int, _CachedUrl> _urls = {};
  final Map<int, Future<String>> _inFlight = {};
  final Map<int, double> _progress = {};

  /// Presigned URL for [fileId]; cached until shortly before it expires.
  /// Concurrent callers share one request.
  Future<String> downloadUrl(int fileId) {
    final cached = _urls[fileId];
    if (cached != null && _now().isBefore(cached.expiresAt)) return Future.value(cached.url);
    // The callback must not return the removed future: whenComplete would
    // then wait for it, i.e. for itself.
    return _inFlight[fileId] ??= _fetchUrl(fileId).whenComplete(() {
      _inFlight.remove(fileId);
    });
  }

  Future<String> _fetchUrl(int fileId) async {
    final res = await _api.get('/api/v1/files/$fileId/download') as Map<String, dynamic>;
    final url = res['downloadUrl'] as String;
    final ttl = Duration(seconds: (res['downloadUrlExpiresInSeconds'] as num?)?.toInt() ?? 0);
    final lifetime = ttl > safetyMargin * 2 ? ttl - safetyMargin : ttl ~/ 2;
    _urls[fileId] = _CachedUrl(url, _now().add(lifetime));
    return url;
  }

  /// Drops a URL that failed (e.g. expired early), so the next call fetches a new one.
  void forget(int fileId) => _urls.remove(fileId);

  /// How images are loaded from a URL. Tests override this.
  ImageProvider imageFor(String url) => NetworkImage(url);

  /// 0…1 while [fileId] downloads, otherwise null.
  double? progressOf(int fileId) => _progress[fileId];

  Future<File> _target(Attachment a) async {
    final dir = Directory('${(await _directory()).path}${Platform.pathSeparator}downloads');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    // The file id keeps two files with the same name apart.
    final safe = a.originalName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return File('${dir.path}${Platform.pathSeparator}${a.fileId}-$safe');
  }

  /// Saves [a] into the app's folder (reusing an earlier download of the
  /// same size) and returns the file.
  Future<File> download(Attachment a) async {
    final target = await _target(a);
    if (target.existsSync() && (a.sizeBytes == null || target.lengthSync() == a.sizeBytes)) return target;
    if (_progress.containsKey(a.fileId)) throw StateError('Already downloading');

    _progress[a.fileId] = 0;
    notifyListeners();
    final part = File('${target.path}.part');
    try {
      final response = await _send(a.fileId);
      final total = response.contentLength ?? a.sizeBytes ?? 0;
      final sink = part.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            _progress[a.fileId] = (received / total).clamp(0, 1).toDouble();
            notifyListeners();
          }
        }
      } finally {
        await sink.close();
      }
      if (target.existsSync()) target.deleteSync();
      return part.renameSync(target.path);
    } catch (e) {
      if (part.existsSync()) part.deleteSync();
      if (e is ApiException) rethrow;
      throw ApiException(0, 'Download failed: $e');
    } finally {
      _progress.remove(a.fileId);
      notifyListeners();
    }
  }

  /// GET the presigned URL; an expired one (403) is fetched again once.
  Future<http.StreamedResponse> _send(int fileId) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final url = await downloadUrl(fileId);
      final response = await _http.send(http.Request('GET', Uri.parse(url)));
      if (response.statusCode >= 200 && response.statusCode < 300) return response;
      await response.stream.drain<void>();
      forget(fileId);
      if (response.statusCode != 403 || attempt == 1) {
        throw ApiException(response.statusCode, 'Download failed (${response.statusCode})', code: 'FILE_NOT_FOUND');
      }
    }
    throw StateError('unreachable');
  }

  /// Downloads [a] if needed and opens it in another app.
  /// Returns false when no installed app can open it.
  Future<bool> open(Attachment a) async {
    final file = await download(a);
    return opener.open(file.path, mimeType: a.mimeType);
  }
}
