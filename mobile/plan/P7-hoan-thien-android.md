# P7 — Hoàn thiện Android, bản release, cập nhật docs

## Bối cảnh
Client Flutter Android ở `mobile/` đã đủ tính năng (P0–P6). Đọc `AGENTS.md`, `docs/DEPLOY_VPS.md`,
`mobile/README.md`, **`mobile/plan/UI-GUIDE.md` (toàn bộ, để rà soát lần cuối)**.
**Không thêm FCM hay push server** — giới hạn đã được chấp nhận. Không sửa backend.

## Việc cần làm
1. **Vòng đời app** (`WidgetsBindingObserver`): khi quay lại foreground thì refresh token nếu cần,
   kết nối lại STOMP, tải lại danh sách hội thoại, gọi `GET /api/v1/calls/active`.
   Không rò rỉ subscription hoặc timer.
2. **Thông báo local** (`flutter_local_notifications`), chỉ khi process còn sống mà app ở nền:
   - Tin nhắn mới: tiêu đề là tên hội thoại, nội dung là preview; bấm mở đúng cuộc chat.
   - Cuộc gọi đến: thông báo ưu tiên cao có nút Nghe / Từ chối.
   - Xin quyền `POST_NOTIFICATIONS` trên Android 13+. Dòng "Thông báo" (switch) trong Cài đặt (UI-GUIDE 4.9),
     lưu bằng `shared_preferences`.
3. **Trong lúc gọi:** foreground service có thông báo "Đang trong cuộc gọi", khai báo
   `foregroundServiceType` microphone|camera đúng chuẩn Android 14. Giữ màn hình sáng khi gọi video.
4. **Nhận diện app:** icon launcher (adaptive icon nền primary `#5B5BD6`, biểu tượng bong bóng chat trắng),
   màn splash Android 12+ cùng màu, tên "Messenger Mini". Thanh trạng thái/điều hướng hệ thống đổi màu theo
   chế độ sáng/tối.
5. **Rà soát giao diện lần cuối:** chạy toàn bộ `screenshot_test`, mở từng ảnh, đối chiếu UI-GUIDE
   (màu token, khoảng cách, chữ 130%, chế độ tối, trạng thái rỗng/lỗi/tải). Sửa mọi chỗ lệch và ghi lại
   trong nhật ký.
6. **Bản release:**
   - `signingConfig` đọc từ `android/key.properties`. `key.properties` và keystore nằm trong
     `.gitignore`, **không commit**. Có `key.properties.example`.
   - ProGuard/R8 rules cho Agora nếu cần.
   - Build: `flutter build apk --release --dart-define=API_URL=https://<domain>`.
7. **Docs** (giữ lịch sử, không xóa nội dung cũ):
   - `mobile/README.md`: tính năng, ảnh chụp màn hình chính, cách chạy, build release, giới hạn đã biết
     (không đổ chuông khi app đã bị tắt hẳn vì không có FCM).
   - Thêm mục "Android client" vào `docs/VOICE_CALL.md` và `docs/REALTIME.md`.
   - Chỉ sửa `docs/DECISIONS.md` nếu có quyết định kiến trúc mới.
8. **Giảm dung lượng APK** (bổ sung 2026-12-02: APK debug hiện nặng 353 MB, cài qua USB vào máy thật rất lâu):
   - Liệt kê thư viện native trong APK (`unzip -l build/app/outputs/flutter-apk/app-debug.apk "lib/*"`), ghi kích thước
     từng nhóm vào nhật ký.
   - Loại các extension Agora app không dùng (AI khử ồn, tách nền/segmentation, làm đẹp, nhận diện khuôn mặt, AV1,
     spatial audio, content inspect, clear vision… — kiểm tra đúng tên `.so` thực tế) bằng `packaging.jniLibs.excludes`
     trong `android/app/build.gradle.kts`, hoặc dùng bản SDK nhẹ hơn nếu `agora_rtc_engine` hỗ trợ. Giữ đủ những gì
     gọi thoại/video cần; test `CallMedia` và build vẫn phải xanh.
   - Bản release build bằng `--split-per-abi`; ghi vào README APK nào cho máy nào (máy thật thường dùng `arm64-v8a`).
   - Ghi dung lượng APK debug và release trước/sau vào nhật ký.
9. **Script chạy trên 2 máy** (P0 đã xong trước khi việc này được thêm): tạo `mobile/tool/run-devices.ps1` — với mỗi
   thiết bị trong `adb devices` chạy `adb -s <serial> reverse tcp:8080 tcp:8080`, rồi
   `flutter run -d all --dart-define=API_URL=http://localhost:8080`. Ghi vào README, kèm lưu ý máy LG chỉ hiện ADB khi
   USB ở chế độ "Chỉ sạc". Máy thật của người dùng là LG V30+ Android 9 (API 28): mọi tính năng phải chạy được dưới
   Android 13 (không có hỏi quyền thông báo, không có photo picker hệ thống).

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, build được APK release.
- APK debug và release nhỏ hơn rõ rệt so với 353 MB (số liệu trước/sau ghi trong nhật ký).
- Đã rà soát toàn bộ ảnh chụp theo UI-GUIDE.
- "Cần thử tay": APK release trên máy thật với backend HTTPS trên VPS (đăng nhập, chat, ảnh, gọi,
  thông báo khi app ở nền, icon và splash).
- Commit qua `safe-commit`.
