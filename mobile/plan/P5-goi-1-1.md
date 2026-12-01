# P5 — Gọi 1-1 thoại và video (Agora)

## Bối cảnh
Client Flutter Android ở `mobile/`. Đọc kỹ: `AGENTS.md` (mục Agora), `docs/VOICE_CALL.md`,
`docs/REALTIME.md`, **`mobile/plan/UI-GUIDE.md` mục 4.2, 4.6, 4.10**. Bản web để tham khảo:
`frontend/src/features/call/` (`CallProvider.tsx`, `useAgora.ts`, `ActiveCall`, `IncomingCallModal`,
`CallsPage`). Không sửa backend. **Không lưu Agora token xuống máy.**

## Việc cần làm
1. Thêm `agora_rtc_engine` và `permission_handler`. Khai báo `RECORD_AUDIO`, `CAMERA`,
   `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_CONNECT`. Xin quyền lúc chạy, ngay trước khi vào cuộc gọi;
   bị từ chối thì hiện `ConfirmDialog` giải thích và nút mở Cài đặt hệ thống.
2. `RealtimeService`: subscribe thêm `/user/queue/calls`, parse `CallEvent`
   (type, callId, conversationId, callerId, calleeId, callType, status, agoraChannelName,
   actorId, participants, các mốc thời gian).
3. **`CallController`** (`ChangeNotifier`) đặt phía trên Navigator để cuộc gọi không mất khi chuyển màn.
   Máy trạng thái theo `VOICE_CALL.md`:
   - Gọi đi: `POST /api/v1/calls` với `{conversationId, calleeId, callType: VOICE|VIDEO}`.
   - Nhận: event `INCOMING`. Nếu `callerId == mình` thì **không** đổ chuông (bản đồng bộ đa thiết bị).
   - `POST /api/v1/calls/{id}/accept | reject | cancel | end`.
   - Xử lý `ACCEPTED`, `REJECTED`, `CANCELLED`, `MISSED`, `ENDED`, lỗi `CALLER_BUSY` / `CALLEE_BUSY`
     (map sang câu tiếng Việt trong `lib/shared/errors.dart`).
4. **Media:** `POST /api/v1/calls/{id}/token` → `{agoraChannelName, token, appId, uid, expiresInSeconds}`.
   Join kênh với `uid` = user id dạng số. Người gọi lấy token khi RINGING, người nhận chỉ khi ACCEPTED;
   làm theo đúng thứ tự trong `useAgora.ts`. Hết cuộc gọi thì `leaveChannel` và release engine.
   Renew token khi Agora báo sắp hết hạn.
5. **Màn hình** (UI-GUIDE 4.10): cuộc gọi đến toàn màn (gradient, vòng sóng, nút Từ chối/Nghe 72),
   nhạc chuông + rung; màn đang gọi thoại (đồng hồ, hàng nút Mic · Loa · Camera · Kết thúc);
   màn video (remote toàn màn, PiP kéo được, điều khiển tự ẩn). Không mở được camera thì tiếp tục chỉ có
   tiếng và báo bằng `AppSnack`. Thu nhỏ cuộc gọi khi quay lại app: thanh "Đang trong cuộc gọi · 02:15"
   phía trên, chạm để mở lại.
6. **Bắt kịp khi online lại:** `GET /api/v1/calls/active` mỗi lần STOMP kết nối lại;
   có call trong `ringing` thì mở màn cuộc gọi đến.
7. **Tab Cuộc gọi** (UI-GUIDE 4.2, 4.10): thêm tab thứ 3 vào `NavigationBar`
   (Đoạn chat · Mọi người · Cuộc gọi · Cài đặt). `GET /api/v1/calls`, nhóm theo ngày, nút gọi lại.
   Bật nút "Gọi lại" ở thẻ CALL (P3), nút 📞 🎥 ở header chat 1-1, nút gọi ở `UserTile` và Thông tin hội thoại.

## Giao diện
- Test chống overflow và ảnh chụp cho: cuộc gọi đến (thoại, video), đang gọi thoại, gọi video (dùng khung
  giả thay cho view Agora trong test), thanh cuộc gọi thu nhỏ, tab Cuộc gọi (có dữ liệu và rỗng).
- Mở ảnh tự soát: nút điều khiển cách đều, không bị che bởi thanh điều hướng hệ thống.

## Test
Unit test `CallController` với API/realtime giả: luồng gọi đi/đến, bỏ qua `INCOMING` của chính mình,
event đến sai thứ tự, trạng thái kết thúc không đổi được nữa.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, `flutter build apk --debug` thành công, đã tự soát ảnh.
- "Cần thử tay": app ↔ web và app ↔ app — gọi thoại, gọi video, từ chối, hủy, để nhỡ (45 giây),
  cúp máy; lịch sử và thẻ CALL hiện đúng.
- Commit qua `safe-commit`.
