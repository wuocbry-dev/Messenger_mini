import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:messenger_mini/core/api_client.dart';
import 'package:messenger_mini/features/file/upload_service.dart';
import 'package:messenger_mini/shared/errors.dart';

const _uploadUrl = 'https://r2.example.com/bucket/messenger/u1/abc.png?X-Amz-Signature=sig';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late List<http.Request> requests;
  late int putStatus;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'accessToken': 'jwt', 'refreshToken': 'r'});
    requests = [];
    putStatus = 200;
  });

  Future<UploadService> service() async {
    final client = MockClient((req) async {
      requests.add(req);
      if (req.url.path == '/api/v1/files') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json(201, {
          'fileId': 17,
          'objectKey': 'messenger/u1/abc.png',
          'originalName': body['originalName'],
          'mimeType': body['mimeType'],
          'sizeBytes': body['sizeBytes'],
          'uploadUrl': _uploadUrl,
          'uploadUrlExpiresInSeconds': 900,
        });
      }
      return http.Response('', putStatus);
    });
    final api = ApiClient(client: client);
    await api.loadSession();
    return UploadService(api, client: client);
  }

  final bytes = Uint8List.fromList(List.generate(200 * 1024, (i) => i % 251));

  test('prepares, then PUTs the bytes to the presigned URL without Authorization', () async {
    final progress = <double>[];
    final file = await (await service()).upload(fileName: 'photo.PNG', bytes: bytes, onProgress: progress.add);

    expect(requests.map((r) => '${r.method} ${r.url.host}${r.url.path}'), [
      'POST 10.0.2.2/api/v1/files',
      'PUT r2.example.com/bucket/messenger/u1/abc.png',
    ]);

    final prepare = requests[0];
    expect(prepare.headers['Authorization'], 'Bearer jwt');
    expect(jsonDecode(prepare.body), {
      'originalName': 'photo.PNG',
      'mimeType': 'image/png',
      'sizeBytes': bytes.length,
      'checksumSha256': null,
    });

    final put = requests[1];
    expect(put.url.toString(), _uploadUrl);
    expect(put.headers['Content-Type'], 'image/png');
    expect(put.headers.containsKey('Authorization'), isFalse);
    expect(put.bodyBytes, bytes);

    expect(file.objectKey, 'messenger/u1/abc.png');
    expect(file.fileId, 17);
    expect(progress.first, 0);
    expect(progress.last, 1);
    expect(progress, orderedEquals([...progress]..sort()));
  });

  test('a failed PUT is reported as UPLOAD_FAILED', () async {
    putStatus = 403;
    final upload = (await service()).upload(fileName: 'a.jpg', bytes: bytes);
    await expectLater(
      upload,
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'UPLOAD_FAILED').having((e) => e.status, 'status', 403)),
    );
    try {
      await upload;
    } catch (e) {
      expect(friendlyError(e), 'Tải tệp lên không thành công, vui lòng thử lại.');
    }
  });

  test('unsupported type and oversize files are rejected before any request', () async {
    final s = await service();
    await expectLater(
      s.upload(fileName: 'photo.heic', bytes: bytes),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'UNSUPPORTED_MIME_TYPE')),
    );
    await expectLater(
      s.upload(fileName: 'movie.mp4', bytes: bytes, mimeType: 'video/mp4'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'UNSUPPORTED_MIME_TYPE')),
    );
    expect(() => UploadService.validate('image/png', UploadService.maxBytes + 1),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FILE_TOO_LARGE')));
    expect(requests, isEmpty);
  });

  test('MIME type comes from the extension', () {
    expect(UploadService.mimeTypeFor('a.JPG'), 'image/jpeg');
    expect(UploadService.mimeTypeFor('a.jpeg'), 'image/jpeg');
    expect(UploadService.mimeTypeFor('báo cáo.pdf'), 'application/pdf');
    expect(UploadService.mimeTypeFor('notes.txt'), 'text/plain');
    expect(UploadService.mimeTypeFor('archive.zip'), 'application/zip');
    expect(UploadService.mimeTypeFor('noext'), isNull);
    expect(UploadService.mimeTypeFor('weird.'), isNull);
  });
}
