# Tiến độ lộ trình Flutter Android

File này là nguồn sự thật về việc đã làm tới đâu. Agent chạy `/mobile-next`
đọc file này để biết bước tiếp theo, và **cập nhật nó trong lúc làm** để nếu
session bị ngắt thì session sau làm tiếp được.

Trạng thái hợp lệ: `Chưa làm` · `Đang làm` · `Xong`

| Bước | File | Trạng thái | Ngày xong | Commit |
|---|---|---|---|---|
| P0 | [P0-nen-tang.md](P0-nen-tang.md) | Xong | 2026-12-01 | Thêm client Flutter Android bản v1 và lộ trình mobile |
| P1 | [P1-giao-dien-nen.md](P1-giao-dien-nen.md) | Chưa làm | | |
| P2 | [P2-tai-khoan.md](P2-tai-khoan.md) | Chưa làm | | |
| P3 | [P3-chat-day-du.md](P3-chat-day-du.md) | Chưa làm | | |
| P4 | [P4-anh-va-file.md](P4-anh-va-file.md) | Chưa làm | | |
| P5 | [P5-goi-1-1.md](P5-goi-1-1.md) | Chưa làm | | |
| P6 | [P6-goi-nhom.md](P6-goi-nhom.md) | Chưa làm | | |
| P7 | [P7-hoan-thien-android.md](P7-hoan-thien-android.md) | Chưa làm | | |

Cột "Commit" ghi dòng tiêu đề commit của bước đó (hash tra bằng `git log --grep`).

Mọi bước có giao diện phải theo [UI-GUIDE.md](UI-GUIDE.md) và tự soát ảnh chụp màn hình (UI-GUIDE mục 7).

## Nhật ký

Mỗi bước có một mục bên dưới. Agent ghi lại:
- **Đã xong:** số thứ tự các việc trong file bước đã làm xong (ví dụ `1, 2, 4`).
- **Đang dở:** việc đang làm và còn thiếu gì.
- **Kết quả kiểm tra:** lệnh đã chạy và kết quả thật (pass/fail, số test).
- **Soát giao diện:** các màn đã chụp ảnh, những gì đã sửa sau khi xem ảnh.
- **Cần thử tay:** những gì agent không tự kiểm chứng được (ví dụ gọi thật giữa 2 máy).
- **Ghi chú cho bước sau:** quyết định, giới hạn, việc để lại.

### P0
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 20 passed.
  `flutter build apk --debug`: thành công. Build/analyze ban đầu đã sạch, không phải sửa code app.
- **Soát giao diện:** Bước này không đổi giao diện; chỉ thêm widget test validate form đăng nhập.
- **Cần thử tay:**
  - Chạy trên điện thoại thật: `adb reverse tcp:8080 tcp:8080` +
    `flutter run --dart-define=API_URL=http://localhost:8080`, đăng nhập và nhắn tin với backend thật.
  - Trên emulator từng gặp `DevFSException ... Lost connection to device` sau khi cài app: app vẫn chạy,
    chỉ mất kết nối debug (emulator chậm). Chạy lại `flutter run` hoặc `flutter attach`.
- **Ghi chú cho bước sau:**
  - `.gitignore` đã đủ: `local.properties`, `android/.gradle`, `.idea`, `build/`, `.dart_tool`, `*.iml`,
    `.flutter-plugins-dependencies` đều bị ignore, không phải sửa.
  - Tên app "Messenger Mini" (manifest + `MaterialApp.title`), applicationId `com.team503.messenger_mini`: giữ nguyên.
  - App dùng `package:material_ui/material_ui.dart` (Material tách khỏi framework ở Flutter 3.50), không phải
    `package:flutter/material.dart`.
  - Test mới: `test/models_test.dart`, `test/api_client_test.dart` (MockClient + `FlutterSecureStorage.setMockInitialValues`),
    `test/login_page_test.dart`. Dùng lại cách mock này cho các bước sau.
  - Đã bỏ dòng `plan/` khỏi `mobile/.gitignore` (người dùng duyệt) để `mobile/plan/` được commit.
  - README mobile có hướng dẫn emulator, máy thật (adb reverse) và xử lý lỗi DevFS.

### P1
_Chưa bắt đầu._

### P2
_Chưa bắt đầu._

### P3
_Chưa bắt đầu._

### P4
_Chưa bắt đầu._

### P5
_Chưa bắt đầu._

### P6
_Chưa bắt đầu._

### P7
_Chưa bắt đầu._
