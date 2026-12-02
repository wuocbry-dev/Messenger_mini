import 'package:flutter_test/flutter_test.dart';

import 'package:messenger_mini/features/call/call_keep_alive.dart';
import 'package:messenger_mini/features/home/home_page.dart';

import 'calls_test.dart' show incomingFromAn;
import 'harness.dart';

void main() {
  testWidgets('dịch vụ nền chạy suốt cuộc gọi thoại, không giữ màn hình sáng', (tester) async {
    final app = await pumpScreen(tester, const HomePage());
    final keepAlive = FakeCallKeepAlive();
    final sync = CallKeepAliveSync(app.calls, keepAlive);
    addTearDown(sync.dispose);

    app.realtime.debugEmit(incomingFromAn(app.backend));
    await pumpFrames(tester, frames: 3);
    expect(keepAlive.log, isEmpty, reason: 'ringing is not a call yet');

    await tester.tap(find.bySemanticsLabel('Nghe'));
    await pumpFrames(tester);
    expect(keepAlive.running, isTrue);
    expect(keepAlive.title, 'Nguyễn Văn An');
    expect(keepAlive.camera, isFalse);
    expect(keepAlive.screenOn, isFalse);

    app.calls.onRemoteJoined(2);
    await pumpFrames(tester, frames: 2);
    expect(keepAlive.log.where((l) => l.startsWith('start')), hasLength(1), reason: 'no restart without a change');

    await app.calls.hangUp();
    await pumpFrames(tester);
    expect(keepAlive.running, isFalse);
    expect(keepAlive.log.last, 'stop');
  });

  testWidgets('bật camera: khai báo camera và giữ màn hình sáng; tắt camera thì bỏ', (tester) async {
    final app = await pumpScreen(tester, const HomePage());
    final keepAlive = FakeCallKeepAlive();
    final sync = CallKeepAliveSync(app.calls, keepAlive);
    addTearDown(sync.dispose);

    app.realtime.debugEmit(incomingFromAn(app.backend));
    await pumpFrames(tester, frames: 3);
    await tester.tap(find.bySemanticsLabel('Nghe'));
    await pumpFrames(tester);
    expect(keepAlive.camera, isFalse);

    await app.calls.toggleCamera();
    await pumpFrames(tester, frames: 2);
    expect(keepAlive.camera, isTrue, reason: 'service restarted with the camera type');
    expect(keepAlive.screenOn, isTrue);

    await app.calls.toggleCamera();
    await pumpFrames(tester, frames: 2);
    expect(keepAlive.camera, isFalse);
    expect(keepAlive.screenOn, isFalse);

    app.calls
      ..onRemoteJoined(2)
      ..onRemoteVideo(2, true);
    await pumpFrames(tester, frames: 2);
    expect(keepAlive.screenOn, isTrue, reason: 'watching the other person');
    expect(keepAlive.running, isTrue);
  });
}
