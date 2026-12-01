# P0 — Ổn định nền và commit bản v1

## Bối cảnh
Messenger Mini có backend Spring Boot (REST `/api/v1`, STOMP native tại `/ws`) và
web React. Thư mục `mobile/` là client Flutter Android bản v1 (auth, chat text,
typing, receipts, presence, profile) và **chưa được commit**.

Đọc trước: `AGENTS.md`, `mobile/README.md`, `docs/REALTIME.md`. Không sửa backend.

## Mục tiêu
Làm cho `mobile/` chạy ổn định trên emulator và điện thoại thật, rồi commit làm nền.

## Việc cần làm
1. Chạy `flutter pub get`, `flutter analyze`, `flutter build apk --debug`. Sửa mọi lỗi và cảnh báo.
2. Kiểm tra `.gitignore` (gốc repo, `mobile/`, `mobile/android/`): không được commit
   `android/local.properties`, `android/.gradle`, `.idea`, `build/`, `.dart_tool`, `*.iml`,
   `.flutter-plugins-dependencies`. Nếu file nào trong số này đang không bị ignore thì thêm vào.
3. Kết nối với backend:
   - Emulator dùng mặc định `http://10.0.2.2:8080`.
   - Máy thật dùng `adb reverse tcp:8080 tcp:8080` và `--dart-define=API_URL=http://localhost:8080`.
   - Ghi cả hai cách vào `mobile/README.md`. Không nới `network_security_config` cho IP LAN.
4. Tên app là "Messenger Mini". Giữ applicationId `com.team503.messenger_mini`.
5. Thêm test:
   - Unit test parse model: `parseDate` đọc LocalDateTime không có offset thành UTC;
     `MessageResponse` có `attachments`/`call` bằng null hoặc thiếu field.
   - Unit test refresh token của `ApiClient` (mock http): 401 → refresh → retry đúng 1 lần;
     refresh thất bại thì đăng xuất.
   - Widget test màn đăng nhập (validate form).
6. Khi analyze, test và build đều đạt: commit toàn bộ thay đổi đang chờ — `mobile/`,
   `AGENTS.md`, `README.md`, `docs/DECISIONS.md` (ADR-008), `.claude/skills/`, `.githooks/`,
   `.gitignore` — bằng skill `safe-commit`. Liệt kê các file sẽ commit trước khi commit.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, `flutter build apk --debug` thành công.
- README có hướng dẫn chạy trên emulator và máy thật.
- Đã commit qua `safe-commit`.
