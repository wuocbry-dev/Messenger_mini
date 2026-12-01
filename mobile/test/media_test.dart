import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/core/models.dart';
import 'package:messenger_mini/features/chat/attachment_picker.dart';
import 'package:messenger_mini/features/chat/attachment_sender.dart';
import 'package:messenger_mini/features/file/media_repository.dart';
import 'package:messenger_mini/features/file/upload_service.dart';
import 'package:messenger_mini/features/user/image_source_picker.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

class _Opener implements FileOpener {
  final opened = <String>[];

  @override
  Future<bool> open(String path, {String? mimeType}) async {
    opened.add(path);
    return true;
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({'accessToken': 'jwt', 'refreshToken': 'r'}));

  group('MediaRepository: download URL cache', () {
    late DateTime now;
    late int calls;
    late MediaRepository media;

    setUp(() async {
      now = DateTime(2026, 12, 1, 10);
      calls = 0;
      final client = MockClient((req) async {
        calls++;
        return _json(200, {
          'fileId': 7,
          'downloadUrl': 'https://r2.example.com/f7?sig=$calls',
          'downloadUrlExpiresInSeconds': 900,
        });
      });
      final api = ApiClient(client: client);
      await api.loadSession();
      media = MediaRepository(api, client: client, now: () => now);
    });

    test('reuses the URL until shortly before it expires, then fetches a new one', () async {
      expect(await media.downloadUrl(7), 'https://r2.example.com/f7?sig=1');
      now = now.add(const Duration(minutes: 14));
      expect(await media.downloadUrl(7), 'https://r2.example.com/f7?sig=1');
      expect(calls, 1);
      // 900 s TTL minus the 30 s margin: at 14:31 it is stale.
      now = now.add(const Duration(seconds: 31));
      expect(await media.downloadUrl(7), 'https://r2.example.com/f7?sig=2');
      expect(calls, 2);
    });

    test('concurrent callers share one request; forget() forces a refresh', () async {
      final both = await Future.wait([media.downloadUrl(7), media.downloadUrl(7)]);
      expect(both.toSet(), hasLength(1));
      expect(calls, 1);
      media.forget(7);
      await media.downloadUrl(7);
      expect(calls, 2);
    });
  });

  group('MediaRepository: download and open', () {
    test('streams into the app folder with progress, then reuses the file', () async {
      final tmp = Directory.systemTemp.createTempSync('media_test');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final body = List<int>.generate(300000, (i) => i % 256);
      var gets = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/download')) {
          return _json(200, {'downloadUrl': 'https://r2.example.com/a.pdf', 'downloadUrlExpiresInSeconds': 900});
        }
        gets++;
        return http.Response.bytes(body, 200);
      });
      final api = ApiClient(client: client);
      await api.loadSession();
      final opener = _Opener();
      final media = MediaRepository(api, client: client, opener: opener, directory: () async => tmp);
      final progress = <double>[];
      media.addListener(() {
        final p = media.progressOf(5);
        if (p != null) progress.add(p);
      });
      final a = Attachment(id: 1, fileId: 5, originalName: 'báo cáo/1.pdf', mimeType: 'application/pdf', sizeBytes: body.length);

      expect(await media.open(a), isTrue);
      final file = File(opener.opened.single);
      expect(file.readAsBytesSync(), body);
      expect(file.path, endsWith('5-báo cáo_1.pdf'));
      expect(progress, isNotEmpty);
      expect(media.progressOf(5), isNull);

      await media.open(a);
      expect(gets, 1, reason: 'second open uses the saved file');
    });

    test('an expired URL (403) is fetched again once', () async {
      final tmp = Directory.systemTemp.createTempSync('media_test');
      addTearDown(() => tmp.deleteSync(recursive: true));
      var urls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/download')) {
          urls++;
          return _json(200, {'downloadUrl': 'https://r2.example.com/x?v=$urls', 'downloadUrlExpiresInSeconds': 900});
        }
        return req.url.query == 'v=1' ? http.Response('expired', 403) : http.Response('ok', 200);
      });
      final api = ApiClient(client: client);
      await api.loadSession();
      final media = MediaRepository(api, client: client, directory: () async => tmp);
      final f = await media.download(Attachment(id: 1, fileId: 9, originalName: 'a.txt'));
      expect(f.readAsStringSync(), 'ok');
      expect(urls, 2);
    });
  });

  test('IMAGE for images, FILE for the rest', () {
    expect(attachmentTypeFor('image/png'), 'IMAGE');
    expect(attachmentTypeFor('IMAGE/JPEG'), 'IMAGE');
    expect(attachmentTypeFor('application/pdf'), 'FILE');
    expect(attachmentTypeFor('text/plain'), 'FILE');
    expect(attachmentTypeFor(null), 'FILE');
  });

  group('AttachmentSender', () {
    late List<http.Request> requests;
    late Completer<void>? holdPut;
    late int attachStatus;

    Future<AttachmentSender> sender({void Function(ChatMessage)? onSent}) async {
      requests = [];
      final client = MockClient((req) async {
        requests.add(req);
        if (req.url.path == '/api/v1/files') {
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          return _json(201, {
            'fileId': 42,
            'objectKey': 'k',
            'originalName': b['originalName'],
            'mimeType': b['mimeType'],
            'sizeBytes': b['sizeBytes'],
            'uploadUrl': 'https://r2.example.com/put',
            'uploadUrlExpiresInSeconds': 900,
          });
        }
        if (req.url.host == 'r2.example.com') {
          await holdPut?.future;
          return http.Response('', 200);
        }
        if (attachStatus != 200) return _json(attachStatus, {'code': 'INTERNAL_ERROR', 'message': 'x'});
        final b = jsonDecode(req.body) as Map<String, dynamic>;
        return _json(200, {
          'id': 900,
          'conversationId': 3,
          'senderId': 1,
          'senderDisplayName': 'Me',
          'type': b['type'],
          'createdAt': '2026-12-01T10:00:00',
          'attachments': [
            {'id': 1, 'fileId': b['fileId'], 'attachmentType': b['type'], 'mimeType': 'image/png', 'originalName': 'a.png', 'sizeBytes': 4},
          ],
        });
      });
      final api = ApiClient(client: client);
      await api.loadSession();
      return AttachmentSender(api: api, uploads: UploadService(api, client: client), conversationId: 3, onSent: onSent);
    }

    final png = PickedImage(name: 'a.png', bytes: Uint8List.fromList([1, 2, 3, 4]), mimeType: 'image/png');

    setUp(() {
      holdPut = null;
      attachStatus = 200;
    });

    test('upload → attach with the file id and type; the bubble goes away', () async {
      final sent = <ChatMessage>[];
      final s = await sender(onSent: sent.add);
      final p = s.send(png);
      expect(s.pending.single.isImage, isTrue);
      await pumpEventQueue();
      expect(requests.map((r) => r.url.path).toList(), ['/api/v1/files', '/put', '/api/v1/conversations/3/attachments']);
      expect(jsonDecode(requests.last.body), {'conversationId': 3, 'fileId': 42, 'type': 'IMAGE'});
      expect(s.pending, isEmpty);
      expect(sent.single.id, 900);
      expect(p.fileId, 42);
    });

    test('a STOMP echo with the same file id removes the temporary bubble', () async {
      attachStatus = 500; // the REST answer is lost, the echo still arrives
      final s = await sender();
      s.send(png);
      await pumpEventQueue();
      expect(s.pending.single.state, PendingState.failed);
      s.onIncoming(ChatMessage.fromJson({
        'id': 901,
        'conversationId': 3,
        'senderId': 1,
        'type': 'IMAGE',
        'createdAt': '2026-12-01T10:00:00',
        'attachments': [
          {'id': 1, 'fileId': 42, 'originalName': 'a.png'},
        ],
      }));
      expect(s.pending, isEmpty);
    });

    test('a failed send can be retried without uploading again', () async {
      attachStatus = 500;
      final s = await sender();
      final p = s.send(png);
      await pumpEventQueue();
      expect(p.state, PendingState.failed);
      expect(p.error, isNotNull);
      attachStatus = 200;
      s.retry(p);
      await pumpEventQueue();
      expect(s.pending, isEmpty);
      expect(requests.where((r) => r.url.path == '/api/v1/files'), hasLength(1));
    });

    test('cancel during the upload sends nothing', () async {
      holdPut = Completer<void>();
      final s = await sender();
      final p = s.send(PickedImage(name: 'big.pdf', bytes: Uint8List(400 * 1024), mimeType: 'application/pdf'));
      await pumpEventQueue(times: 3);
      s.cancel(p);
      holdPut!.complete();
      await pumpEventQueue();
      expect(s.pending, isEmpty);
      expect(requests.any((r) => r.url.path.endsWith('/attachments')), isFalse);
    });

    test('bad type or size is refused before anything is shown or sent', () async {
      final s = await sender();
      expect(() => s.send(PickedImage(name: 'clip.mp4', bytes: Uint8List(4))),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'UNSUPPORTED_MIME_TYPE')));
      expect(() => s.send(PickedImage(name: 'huge.zip', bytes: Uint8List(UploadService.maxBytes + 1))),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FILE_TOO_LARGE')));
      expect(s.pending, isEmpty);
      expect(requests, isEmpty);
    });
  });
}
