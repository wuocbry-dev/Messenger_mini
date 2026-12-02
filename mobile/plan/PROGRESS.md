# Tiến độ lộ trình Flutter Android

File này là nguồn sự thật về việc đã làm tới đâu. Agent chạy `/mobile-next`
đọc file này để biết bước tiếp theo, và **cập nhật nó trong lúc làm** để nếu
session bị ngắt thì session sau làm tiếp được.

Trạng thái hợp lệ: `Chưa làm` · `Đang làm` · `Xong`

| Bước | File | Trạng thái | Ngày xong | Commit |
|---|---|---|---|---|
| P0 | [P0-nen-tang.md](P0-nen-tang.md) | Xong | 2026-12-01 | Thêm client Flutter Android bản v1 và lộ trình mobile |
| P1 | [P1-giao-dien-nen.md](P1-giao-dien-nen.md) | Xong | 2026-12-01 | Làm lại giao diện app mobile theo design system mới |
| P2 | [P2-tai-khoan.md](P2-tai-khoan.md) | Xong | 2026-12-01 | Thêm quên mật khẩu, sửa hồ sơ và ảnh đại diện cho app mobile |
| P3 | [P3-chat-day-du.md](P3-chat-day-du.md) | Xong | 2026-12-01 | Thêm chat nhóm, thông tin hội thoại và tin cuộc gọi cho app mobile |
| P4 | [P4-anh-va-file.md](P4-anh-va-file.md) | Xong | 2026-12-01 | Thêm gửi và xem ảnh, file cho app mobile |
| P5 | [P5-goi-1-1.md](P5-goi-1-1.md) | Xong | 2026-12-02 | Thêm gọi thoại và video 1-1 qua Agora cho app mobile |
| P6 | [P6-goi-nhom.md](P6-goi-nhom.md) | Xong | 2026-12-02 | Thêm gọi nhóm, mời thêm người và tham gia giữa chừng cho app mobile |
| P7 | [P7-hoan-thien-android.md](P7-hoan-thien-android.md) | Đang làm | | |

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
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 126 passed (gồm `test/ui/`:
  mọi màn × 3 cấu hình, test component, test format/lỗi/MessageLayout). `flutter test screenshot_test
  --update-goldens`: 38 ảnh. `flutter build apk --debug`: thành công (sau khi thêm `kotlin.incremental=false`).
- **Soát giao diện:** Đã chụp và mở xem sáng + tối: đăng nhập, đăng nhập lỗi validate, đăng ký, màn chờ,
  mất kết nối máy chủ, Đoạn chat (có dữ liệu + đang soạn tin, đang tải, rỗng, lỗi + mất kết nối),
  Mọi người (có dữ liệu, rỗng), Cài đặt, sheet Giao diện, hộp thoại Đăng xuất, hộp thoại đổi tên,
  chat 1-1 (có chạm hiện giờ), chat nhóm (đang soạn + mất kết nối), chat rỗng, composer nhiều dòng.
  Đã sửa sau khi xem ảnh:
  - Tiêu đề app bar dính mép trái (theme đặt `titleSpacing: 0`) → bỏ ở theme; màn chat chỉ dùng 0 khi có nút quay lại.
  - Avatar nhóm chồng nhiều che mất chữ cái → thu avatar con còn 62%.
  - Icon "Tin nhắn mới" dạng đặc quá nặng → `edit_outlined`.
  - Bong bóng người khác: avatar bị kéo xuống ngang dòng giờ → avatar thẳng đáy bong bóng, giờ/trạng thái thụt dưới bong bóng.
  - Cài đặt: giá trị ("Sáng", máy chủ, phiên bản) nằm giữa dòng → căn phải; đường chia thẳng hàng với nhãn (indent 52).
  - Hàng "Đang hoạt động" tràn 0.2px ở chữ 130% (chiều cao cố định) → dùng Row cuộn ngang tự cao theo chữ.
  - Harness: chụp sau khi animation xong (chữ lỗi validate, màu nút gửi).
  Giới hạn đã biết: emoji hiện "NO GLYPH" trong ảnh test vì không có font emoji; trên máy thật bình thường.
- **Cần thử tay:**
  - Xem tất cả các màn trên emulator/máy thật ở chế độ sáng và tối (Cài đặt → Giao diện), và đổi cỡ chữ hệ thống lên lớn.
  - Mở bàn phím ở đăng nhập/đăng ký/màn chat: nút chính vẫn cuộn tới được, danh sách tin giữ ở đáy.
  - Chat thật giữa 2 tài khoản: typing 3 chấm, "Đã xem", nút "↓" có badge khi cuộn lên rồi có tin mới.
  - Kéo để làm mới ở tab Đoạn chat / Mọi người; badge số chưa đọc trên tab.
- **Ghi chú cho bước sau:**
  - Token ở `lib/shared/theme/` (`context.colors`, `AppText`, `AppSpacing`, `AppRadius`); component ở
    `lib/shared/ui/` (import `shared/ui/ui.dart`). Không dùng `Color(0x...)` trong `lib/features`.
  - Lỗi backend → `friendlyError()` / `AppSnack.error()` (`lib/shared/errors.dart`). ChatStore lưu câu tiếng Việt.
  - Test màn mới: `screenTest(...)` + `pumpScreen(...)` trong `test/ui/harness.dart`, dữ liệu giả ở
    `test/ui/fake_backend.dart` (thêm endpoint mới vào `_handle`). Ảnh: thêm `shot(...)` trong
    `screenshot_test/screens_golden_test.dart`. Gõ typing giả bằng `emitTyping(app, conv, user)`.
  - `RealtimeService.debugEmit` (@visibleForTesting) để test bơm sự kiện realtime.
  - `HomePage(initialTab:)` để mở thẳng một tab. Tab Cuộc gọi thêm ở P5 vào `NavigationBar` + `IndexedStack`.
  - Chưa có: nút đính kèm trong composer (P4), nút gọi + màn thông tin hội thoại ở header chat (P5/sau),
    màn Sửa hồ sơ/Đổi mật khẩu/Quên mật khẩu (P2) — Cài đặt hiện chỉ có thẻ hồ sơ (đổi tên), Giao diện,
    Máy chủ, Phiên bản, Đăng xuất. Tin IMAGE/FILE/CALL đang là bong bóng nhãn tạm (P4/P5 thay bằng thẻ thật).
  - Thêm dependency `shared_preferences` (lưu chế độ giao diện); font Inter 4.1 bundle trong `assets/fonts/`.
  - `android/gradle.properties`: `kotlin.incremental=false` vì pub cache (C:) và project (D:) khác ổ làm
    Kotlin incremental cache hỏng khi build plugin.

### P2
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6, 7, giao diện, test, README
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 159 passed (thêm
  `test/upload_service_test.dart`, `test/ui/account_screens_test.dart`). `flutter test screenshot_test
  --update-goldens`: 48 ảnh. `flutter build apk --debug`: thành công. Đã cài APK lên emulator-5554 và mở app.
- **Soát giao diện:** Đã chụp và mở xem: đăng nhập (có "Quên mật khẩu?"), Quên mật khẩu (form, đã gửi),
  Đặt mật khẩu mới (lỗi validate), Sửa hồ sơ (ban đầu, bottom sheet chọn ảnh, sau khi chọn ảnh + đổi tên),
  Cài đặt (nhóm Tài khoản). Đã sửa sau khi xem ảnh:
  - `AuthFrame` tràn 14px khi form hiện lỗi trên màn thấp (intrinsic height của ô nhập không tính dòng lỗi)
    → viết lại bằng `LayoutBuilder` + `minHeight` + `spaceBetween`.
  - Bản sửa đầu dùng `Center` làm mất `minHeight`, nội dung bị đẩy xuống giữa màn → bỏ `Center`, căn ngang
    bằng padding tính từ bề rộng.
- **Cần thử tay:**
  - Đổi avatar trên app (chụp ảnh + chọn thư viện) rồi xem trên web; gỡ ảnh. Cần backend có cấu hình R2.
  - Quên mật khẩu: nhận email thật, dán link vào app, đặt mật khẩu mới, đăng nhập lại.
  - Đổi mật khẩu từ Cài đặt: sau khi đặt xong app về màn đăng nhập (backend thu hồi mọi phiên).
  - Android 13+: chọn ảnh mở photo picker hệ thống, không hỏi quyền đọc ảnh; chụp ảnh hỏi quyền CAMERA.
  - Avatar người khác hiện ở danh sách / chat; để quá 15 phút (hết hạn URL) rồi mở lại vẫn hiện.
- **Ghi chú cho bước sau:**
  - Upload dùng chung cho P4: `context.read<UploadService>().upload(fileName:, bytes:, mimeType:, onProgress:)`
    → `UploadedFile.objectKey` / `fileId`. Kiểm tra trước: `UploadService.validate(...)`, `mimeTypeFor(name)`.
  - Chọn ảnh: `ImageSourcePicker` / `DeviceImagePicker` (`lib/features/user/image_source_picker.dart`), đã bật
    photo picker Android ở `main`. Test dùng picker giả.
  - `AppAvatar` có `image:` (ảnh cục bộ) và `onImageError:`; danh sách gọi `ChatStore.avatarFailed`, của mình gọi
    `AuthController.reloadMe` (đều giới hạn 1 lần/phút).
  - `AuthController`: `requestPasswordReset`, `resetPassword`, `signOutLocally`, `updateProfile`, `reloadMe`;
    `parseResetToken()` nhận cả link `?token=` lẫn mã.
  - `AppTextField` có `trailing:` (nút ở cuối ô) và `validateOnChange`.
  - Fake backend test có thêm `/files`, PUT R2 (`r2PutStatus`), `PATCH /users/me/profile`, `/auth/password/*`
    (token hợp lệ: `good-token`) và ghi lại `requests`.
  - Thêm dependency: `image_picker`, `image_picker_android`, `image_picker_platform_interface`.
    Manifest: quyền `CAMERA` + `uses-feature camera required=false` + query `IMAGE_CAPTURE`.
  - Hộp thoại đổi tên ở Cài đặt đã bỏ, thay bằng màn Sửa hồ sơ.

### P3
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6, 7, 8, giao diện, test, README
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 240 passed (thêm
  `test/chat_text_test.dart` — 55 test call/tên/typing/preview/gộp trang — và `test/ui/chat_full_test.dart`).
  `flutter test screenshot_test --update-goldens`: 62 ảnh. `flutter build apk --debug`: thành công.
  Đã cài APK lên emulator-5554 và mở app.
- **Soát giao diện:** Đã chụp và mở xem: chat nhóm (file, ảnh, CALL nhỡ / CALL nhóm video có thời lượng,
  SYSTEM, typing, mất kết nối), sheet Soạn tin, Tạo nhóm (đã chọn 2 người), Thêm người (thành viên bị khóa),
  Thông tin 1-1 và nhóm, danh sách hội thoại (preview cuộc gọi theo người xem). Đã sửa sau khi xem ảnh:
  - Tên file trong thẻ bị cắt cuối làm mất đuôi `.pdf` → cắt giữa theo bề rộng thật của thẻ.
  - Ảnh màn chọn người dính hiệu ứng chạm → harness chờ lâu hơn trước khi chụp.
  Ngoài ra: regex emoji trong `format.dart` chứa ký tự vô hình (U+FE0F, U+200D) từ P1 → đổi lại thành escape.
- **Cần thử tay:**
  - Tạo nhóm 3 người trên app, chat qua lại với bản web (tên người gửi, avatar cuối nhóm, typing nhiều người).
  - Thêm người vào nhóm từ màn Thông tin; người mới thấy nhóm trên web.
  - Cuộn lên trong hội thoại dài (> 30 tin) để tải tin cũ, trong lúc người kia đang nhắn: không trùng, không nhảy.
  - Gọi từ web (nhỡ / có nghe) rồi xem thẻ cuộc gọi trên app ở cả hai phía.
- **Ghi chú cho bước sau:**
  - `lib/features/chat/chat_text.dart`: `describeCallMessage` / `callPreview` (port `callMessage.ts`),
    `typingLabel`, `messagePreview`, `mergeNewestFirst` (gộp trang + STOMP, khử trùng theo id).
  - `message_cards.dart`: `CallMessageCard` (nút "Gọi lại" đang `onCallBack: null` — P5 nối vào),
    `ImagePlaceholderCard`, `FileCard` (nút tải `onDownload: null` — P4 nối vào). P4 thay
    `ImagePlaceholderCard` bằng ảnh thật trong `MessageRow._content`.
  - Model: `ChatMessage.call` (`MessageCall`), `ChatMessage.attachments` (`Attachment`), `Member.isOwner`.
  - `ChatStore`: `createGroup`, `addMembers`, `refreshConversation`, `upsertConversation`, `searchUsers`.
  - Màn: `PeoplePickerPage.newGroup()` / `.addTo(conversation)`, `ConversationInfoPage` (nút Gọi thoại/video
    đang tắt — P5; mục "Ảnh và file đã chia sẻ" là placeholder — P4), `openNewGroup(context)` ở `home_page.dart`.
    Header chat: chạm tên hoặc ⓘ mở Thông tin; P5 thêm nút gọi vào `actions` của AppBar chat.
  - Fake backend test: hội thoại 11 có đủ loại tin; `FakeBackend(longHistory: n)` tạo hội thoại 15 để test
    phân trang; có `/conversations/group`, `/members`, `/users/search`.
  - `ChatPage.debugMessageCount` (@visibleForTesting) để kiểm tra khử trùng.

### P4
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6, 7, giao diện, test, README
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 273 passed (thêm `test/media_test.dart`
  — cache URL, tải/mở file, gửi đính kèm, khử trùng bong bóng tạm — và `test/ui/attachments_test.dart`).
  `flutter test screenshot_test --update-goldens`: 78 ảnh. `flutter build apk --debug`: thành công; manifest
  gộp chỉ còn quyền INTERNET và CAMERA. Đã cài APK lên emulator-5554 và mở app.
- **Soát giao diện:** Đã chụp và mở xem: chat có ảnh ngang + dọc + file, file tên rất dài, bottom sheet đính kèm,
  ảnh và file đang tải lên, màn xem ảnh, Ảnh/File đã chia sẻ (có dữ liệu, tab File, rỗng). Đã sửa:
  - Dòng "Gửi lỗi · chạm để thử lại" tràn 72px ở chữ 130% → `Flexible` + ellipsis (và cho chạm được).
  - Khi đã đẩy hết dữ liệu nhưng chờ server, chữ "Đang tải lên… 100%" gây hiểu lầm → "Đang gửi…".
  Ghi nhận: viền đen dày quanh nút "↓" trong ảnh là do test vẽ bóng đổ thành nét liền; trên máy thật là bóng mờ.
  Lỗi thật tìm được khi test: `MediaRepository.downloadUrl` dùng `whenComplete(() => map.remove(...))` làm
  Future tự chờ chính nó (treo vĩnh viễn) → sửa callback không trả về Future.
- **Cần thử tay:**
  - Gửi ảnh (thư viện + chụp) và PDF từ app, xem trên web; ảnh/file gửi từ web xem được trên app. Cần backend có R2.
  - Bấm hủy khi đang tải ảnh lớn; tắt mạng giữa chừng rồi "Thử lại".
  - Chạm file PDF: tải về rồi mở bằng app đọc PDF; máy không có app phù hợp thì hiện thông báo.
  - Màn xem ảnh: phóng to/kéo, nút tải về rồi "Mở".
  - Để chat mở quá 15 phút rồi cuộn lại ảnh cũ: URL hết hạn được lấy lại, ảnh vẫn hiện.
- **Ghi chú cho bước sau:**
  - `MediaRepository` (Provider toàn app): `downloadUrl(fileId)` (cache bộ nhớ tới trước hạn 30 s, không lưu đĩa),
    `forget`, `download(attachment)` vào `<documents>/downloads/<fileId>-<tên>`, `open`, `progressOf(fileId)`,
    `imageFor(url)` (test ghi đè). `opener` thay được trong test (`RecordingOpener` ở harness).
  - Gửi đính kèm: `AttachmentSender` (mỗi `ChatPage` một cái) → `POST /files` → PUT R2 → `POST /attachments`;
    `PendingAttachment` âm id; `onIncoming(msg)` khử trùng theo `fileId`. Hủy qua `UploadService.upload(isCancelled:)`.
  - Chọn file: `AttachmentPicker` / `DeviceAttachmentPicker` (`file_picker` với đuôi được phép, ảnh 2048 px).
  - Widget: `AttachmentImage` (có `square:` cho lưới), `AttachmentFile`, `PendingAttachmentBubble`,
    `ImageViewerPage`, `SharedMediaSection` (100 tin mới nhất như web). `FileCard` có `progress`, `width`, `trailing`.
  - Dependency mới: `file_picker`, `path_provider`, `open_filex`. Manifest gỡ `READ_EXTERNAL_STORAGE`,
    `READ_MEDIA_*` mà `open_filex` thêm vào.
  - Test: `TestMediaRepository` (ảnh từ `screenshot_test/fixtures/`, id lẻ = dọc, chẵn = ngang),
    `FakeBackend.holdUpload` giữ PUT R2, `/files/{id}/download`, `/attachments`. Ảnh trong golden cần
    `settleImages` (runAsync) để giải mã.

### P5
- **Bắt đầu:** 2026-12-01
- **Đã xong:** 1, 2, 3, 4, 5, 6, 7, giao diện, test, README
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 327 passed (thêm
  `test/call_controller_test.dart` — 19 test máy trạng thái — và `test/ui/calls_test.dart`).
  `flutter test screenshot_test --update-goldens`: 96 ảnh. `flutter build apk --debug`: thành công (sau khi đặt
  compileSdk 37 và compileSdkVersion cho plugin cũ). Đã cài lên emulator-5554: app mở, logcat không có FATAL.
- **Soát giao diện:** Đã chụp và mở xem: cuộc gọi đến (thoại, video), đang gọi đi, đang gọi thoại (mic tắt, loa bật),
  gọi video (khung giả thay Agora, PiP góc phải), thanh thu nhỏ trên tab Đoạn chat, tab Cuộc gọi (có dữ liệu, rỗng),
  hộp thoại thiếu quyền micro, header chat có nút 📞 🎥. Đã sửa:
  - Nhãn "Đổi camera" bị cắt → nút điều khiển rộng 76 (hàng nút tự xuống dòng trên máy hẹp).
  Lỗi thật tìm được khi test: thanh thu nhỏ nằm trên Navigator nên tooltip crash ("No Overlay") → bỏ tooltip,
  dùng Semantics; thông báo cuộc gọi hiện 2 lần (cả màn chat bên dưới) và mất khi màn cuộc gọi vừa đóng →
  màn cuộc gọi có ScaffoldMessenger riêng, chọn nơi hiện theo trạng thái controller.
- **Cần thử tay:** (cần backend có `AGORA_APP_ID` / `AGORA_APP_CERTIFICATE`)
  - App ↔ web và app ↔ app: gọi thoại, gọi video, từ chối, hủy khi đang đổ chuông, để nhỡ 45 giây, cúp máy.
    Lịch sử ở tab Cuộc gọi và thẻ CALL trong chat hiện đúng ở cả hai phía.
  - Nhạc chuông + rung khi có cuộc gọi đến (máy để chế độ rung / im lặng).
  - Từ chối quyền micro → hộp thoại → Mở Cài đặt. Từ chối camera khi gọi video → chỉ có tiếng.
  - Bật camera giữa cuộc gọi thoại (chuyển sang video), đổi camera trước/sau, kéo khung camera của mình.
  - Thu nhỏ bằng nút ↓ hoặc phím Back, chuyển màn, chạm thanh xanh để mở lại; cuộc gọi > 10 phút (gia hạn token).
  - Tắt app khi đang có người gọi rồi mở lại trong 45 giây → màn cuộc gọi đến hiện ra.
- **Ghi chú cho bước sau:**
  - `CallController` (Provider toàn app, gắn/gỡ theo `AuthController` trong `main.dart`): `startCall`, `accept`,
    `reject`, `hangUp`, `toggleMute/Speaker/Camera`, `switchCamera`, `minimize/restore`, `handleEvent`,
    `refreshRinging`; `notices` (Stream) cho snackbar. Bỏ qua sự kiện của call đã kết thúc (`_finished`).
    P6 mở rộng cho nhóm: `startCall` hiện cần `calleeId`; sự kiện `PARTICIPANT_*`, `CONVERSATION_CHANGED` đang
    chỉ cập nhật `info`.
  - `CallMedia` (interface) / `AgoraCallMedia`: một engine mỗi cuộc gọi; `remoteUids`, `remoteVideoUids` trong
    `ActiveCall` — dùng lại cho lưới gọi nhóm. Nút "Thêm người" (UI-GUIDE) để P6.
  - Giao diện: `CallOverlay` trong `MaterialApp.builder` (Navigator + ScaffoldMessenger riêng), `IncomingCallScreen`,
    `VoiceCallScreen`, `VideoCallScreen`, `MiniCallBar`, `CallControlButton`; `startCallFlow` /
    `ensureCallPermissions` để gọi từ bất cứ màn nào. Tab Cuộc gọi là tab 3 (Cài đặt thành `initialTab: 3`).
  - Nút gọi chỉ bật cho hội thoại 1-1 (header chat, Thông tin, thẻ CALL "Gọi lại"); nhóm để P6.
  - Native: `MainActivity.kt` có channel `messenger_mini/ringer` (start/stop chuông + rung).
  - Android: compileSdk 37 (`permission_handler_android`), root `extra["compileSdkVersion"]=37` cho Agora;
    manifest gỡ `READ_PHONE_STATE`, `FOREGROUND_SERVICE(_MEDIA_PROJECTION)` mà Agora thêm vào.
  - Dữ liệu giả tính theo giờ thật: test nào kiểm nhóm ngày / định dạng giờ phải tính kỳ vọng từ chính dữ liệu
    (đã sửa 2 test bị vỡ khi chạy lúc vừa qua nửa đêm).
  - Test: `test/ui/call_fakes.dart` (`FakeCallMedia`, `FakeRinger`, `FakeCallPermissions`), harness có
    `app.calls`, `emitEvent(app, …)`; fake backend có `/calls*`, `callJson(...)`, `callHistory`, `ringingCalls`.

### P6
- **Bắt đầu:** 2026-12-02
- **Đã xong:** 1, 2, 3, 4, 5, 6, giao diện, test, README
- **Đang dở:** Không.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 379 passed (thêm 17 test nhóm trong
  `test/call_controller_test.dart` — tổng 36 — và `test/ui/group_calls_test.dart` 35 test).
  `flutter test screenshot_test --update-goldens`: 118 ảnh (22 ảnh mới). `flutter build apk --debug`: thành công.
  Đã cài lên emulator-5554: app mở, logcat không có FATAL.
- **Soát giao diện:** Đã chụp và mở xem: lưới 2, 3, 5, 8 người (411 sáng/tối, 5 và 8 người ở 360×640), bottom sheet
  người tham gia, màn "Thêm vào cuộc gọi" (từ cuộc gọi 1-1, có dòng báo tạo nhóm), dải "Tham gia" trong chat nhóm,
  chip "● Đang gọi" trong danh sách, cuộc gọi nhóm đến, thanh thu nhỏ của cuộc gọi nhóm; chụp lại các màn gọi 1-1. Đã sửa:
  - Ô nhỏ (5–8 người trên máy 360): chữ "Đang gọi…" không còn chỗ dưới avatar → chuyển vào nhãn tên, nhãn co giãn
    (test chống overflow bắt được tràn 12px).
  - Thanh thu nhỏ "Cuộc gọi nhóm Nhóm đồ án Mob…" lặp chữ, mất số người → chỉ còn tên nhóm + đồng hồ.
  - Gọi video 1-1 thêm nút "Thêm người" làm hàng nút xuống dòng (5 nút) → "Đổi camera" lên thanh trên cùng như màn nhóm.
- **Cần thử tay:** (cần backend có `AGORA_APP_ID` / `AGORA_APP_CERTIFICATE`)
  - Nhóm 3 người (2 trình duyệt web + 1 app): gọi nhóm từ app và từ web; mời thêm người; một người rời rồi vào lại
    qua dải "Tham gia"; nâng lên video và mỗi người tự bật camera.
  - Viền "đang nói" sáng đúng người; biểu tượng tắt mic khi người khác tắt mic.
  - Đang gọi 1-1 bấm "Thêm người" → nhóm chat mới xuất hiện trong danh sách ở cả hai phía.
  - Rời cuộc gọi nhóm (còn ≥ 2 người) → chip "Đang gọi" hiện lại ở dòng nhóm; cuộc gọi kết thúc → chip mất.
  - Được mời lại vào cuộc gọi đã rời → đổ chuông lại.
- **Ghi chú cho bước sau:**
  - `CallController`: `startCall(calleeId: null, title:)` cho nhóm, `joinCall`, `invite` (ném lỗi cho màn chọn người),
    `joinable` / `joinableIn(conversationId)`, `refreshActive()` (thay `refreshRinging`), làm mới có debounce
    (`refreshDelay`, test dùng `Duration.zero`). `_finished` (đã xong với call) tách với `_ended` (call đã kết thúc):
    call mình đã rời chỉ đổ chuông lại khi status ACCEPTED (được mời lại).
  - `ActiveCall.group` (bắt đầu trong nhóm, `CONVERSATION_CHANGED`, hoặc > 2 người), `room`, `canInvite`, `speaking`,
    `remoteMutedUids`. `CallMediaListener` có thêm `onRemoteMuted`, `onSpeaking` (Agora `enableAudioVolumeIndication`).
  - Giao diện: `group_call.dart` (`callGridShape`, `GroupCallScreen`, `CallGrid`, `CallTile`, `CallParticipantsSheet`),
    `callConversation` (nút gọi: tham gia nếu đang có cuộc gọi, nếu không thì gọi 1-1/nhóm), `JoinCallBanner`,
    `InCallChip` trong `ConversationTile(inCall:)`, `PeoplePickerPage.forCall`. `CallChatLink` quanh `HomePage` (và
    trong harness test) đưa `ChatStore` cho `CallOverlay`.
  - `ChatStore` nghe `CONVERSATION_CHANGED` / `PARTICIPANT_INVITED` để tải lại hội thoại.
  - Fake backend: `groupCallJson`, `joinableCalls`, `/calls/{id}/join`, `/calls/{id}/invite`; `POST /calls` không có
    `calleeId` tạo cuộc gọi nhóm 78 từ thành viên hội thoại.
  - Không có thông báo hệ thống khi app ở nền (cần FCM, chưa được duyệt) — để P7 cân nhắc/hỏi người dùng.

### P7
- **Bắt đầu:** 2026-12-02
- **Đã xong:** 1, 2, 3, 4, 5, 6 (cấu hình), 7, 8, 9
- **Đang dở:** Build release: Smart App Control của Windows chặn `gen_snapshot.exe` / `font-subset.exe`
  ("An Application Control policy has blocked this file") — không phải lỗi code, cần người dùng cho phép.
  Người dùng bổ sung việc 8 (giảm dung lượng APK) và 9 (script `tool/run-devices.ps1`) ngày 2026-12-02: cả hai đã xong.
  Còn lại duy nhất: build release (rồi ghi dung lượng APK release vào mục dưới).
- **Dung lượng APK (việc 8):** thư viện native trong APK debug đủ 3 ABI trước khi sửa = 316,7 MB (x86_64 94,8 · armeabi-v7a 91,3 ·
  arm64-v8a 130,6). Theo nhóm: libflutter (debug) 109,6 · libagora-rtc-sdk 79,0 · libagora-ffmpeg 17,2 · VkLayer validation 15,7
  (chỉ arm64) · extension Agora không dùng ~85 (lip_sync 13,5 · spatial_audio 13,3 · clear_vision 11,9 · ai_noise_suppression 6,0 ·
  audio_beauty 5,5 · segmentation 4,8 · ai_echo_cancellation 4,8 · face_capture 4,4 · av1_encoder 4,1 · content_inspect 3,2 ·
  video_quality_analyzer 2,4 · face_detection 2,2 · screen_capture 1,1) · còn lại < 5 mỗi thư viện.
  Đã làm: `packaging.jniLibs.excludes` bỏ 13 extension Agora + VkLayer; khi có `-Ptarget-platform` (`flutter run`,
  `--target-platform`) chỉ đóng gói thư viện của ABI đó (plugin Flutter ghi đè `ndk.abiFilters` nên lọc lúc đóng gói).
  Agora không có bản SDK nhẹ hơn cho plugin này (`full-sdk` + `full-screen-sharing` cố định trong plugin).
  Kết quả (build sạch): debug đủ 3 ABI **370,5 → 274,4 MB**; debug arm64 (`flutter run` lên máy thật /
  `--target-platform android-arm64`) **128,9 MB**. Lưu ý: APK debug build đè (incremental) giữ "lỗ" của file đã bỏ — số 370 MB
  vẫn còn tới khi xóa APK cũ. Release: chưa đo được (Smart App Control chặn).
- **Script 2 máy (việc 9):** `tool/run-devices.ps1` (`-ReverseOnly`, `-Port`, tham số thêm cho `flutter run`). Đã chạy
  `-ReverseOnly` thật: nhận LG-US998 (V30+, API 28) và emulator-5554 (API 36), `adb reverse` OK trên cả hai. README có cách bật
  USB debugging, LG cần chế độ "Chỉ sạc", wireless debugging (Android 11+).
- **Android 9:** rà lại: quyền thông báo dưới 13 không hỏi (plugin trả trạng thái bật/tắt hệ thống), chọn ảnh/file không cần
  quyền bộ nhớ, `CallService` có nhánh < Android 11. Thêm `SystemChrome.setEnabledSystemUIMode(edgeToEdge)` để thanh điều hướng
  trong suốt như Android 15. Đã cài APK debug arm64 (129 MB, cài 10,5 s) lên LG V30+: app mở, không FATAL, thanh trạng thái/điều
  hướng đúng chế độ sáng.
- **Kết quả kiểm tra:** `flutter analyze`: No issues found. `flutter test`: 404 passed (thêm `test/app_lifecycle_test.dart`,
  `test/ui/notifications_test.dart` 16 test, `test/ui/call_keep_alive_test.dart`). `flutter test screenshot_test
  --update-goldens`: 120 ảnh. `flutter build apk --debug`: thành công. `flutter build apk --release
  --dart-define=API_URL=https://chat.example.com`: **bị chặn** ở bước AOT (Smart App Control), Gradle/Kotlin không lỗi.
- **Soát giao diện:** Chạy lại toàn bộ 120 ảnh, ghép thành 15 tấm (sáng/tối cạnh nhau) và xem hết; phóng to ảnh nào nghi lệch.
  Đã sửa:
  - Công tắc "Thông báo" khi tắt gần như vô hình trên thẻ trắng → `switchTheme` theo token (núm textMuted, viền textMuted,
    nền surfaceAlt; bật: nền primary, núm onPrimary).
  - Dòng phụ của công tắc xuống 2 dòng, hàng chật → "Tin nhắn, cuộc gọi khi chạy nền", padding dọc 8.
  - Logo trong app (đăng nhập, màn chờ) dùng icon `forum` khác icon launcher → vẽ chung hình bong bóng
    (`ChatBubbleMarkPainter`) với launcher, splash và icon thông báo.
  - Thanh trạng thái/điều hướng: nền trong suốt, icon theo sáng/tối (`AppTheme.systemBars`); icon sáng cố định trên màn
    gọi và màn xem ảnh (trước đây icon tối trên nền đen ở chế độ sáng).
  Các màn còn lại (chat, nhóm, đính kèm, gọi 1-1/nhóm, tab Cuộc gọi) không lệch so với lần soát P6.
  Test cũ "Cài đặt xác nhận đăng xuất / chọn giao diện" sửa để cuộn nút ra khỏi vùng thanh tab (danh sách dài hơn).
- **Cần thử tay:** (APK release trên máy thật, backend HTTPS trên VPS)
  - **Sau khi bỏ extension Agora (việc 8):** gọi thoại + video thật giữa LG V30+ và emulator (`tool/run-devices.ps1`):
    có tiếng hai chiều, có hình, đổi camera, tắt/bật mic, viền "đang nói" ở gọi nhóm. Logcat không có lỗi nạp `libagora_*`.
  - Build release sau khi cho phép Flutter SDK trong Smart App Control; cài APK, đăng nhập, chat, gửi ảnh, gọi.
  - Icon launcher (tròn/vuông theo launcher, icon theo chủ đề Android 13), splash Android 12+ nền tím có bong bóng.
  - Android 13+: hỏi quyền thông báo một lần sau đăng nhập; tắt/bật ở Cài đặt.
  - Để app ở nền (bấm Home): nhận tin → thông báo đúng tên hội thoại + preview, bấm mở đúng chat; mở app thì thông báo tin tự xóa.
  - Có người gọi khi app ở nền: chuông + thông báo có Nghe / Từ chối; Nghe → vào cuộc gọi, Từ chối → từ chối.
  - Đang gọi rồi bấm Home: thông báo "Đang trong cuộc gọi", bên kia vẫn nghe được tiếng (Android 14: không bị cắt mic);
    bật camera khi đang ở nền thì quay lại app vẫn gọi tiếp; gọi video thì màn hình không tắt.
  - Tắt mạng / để máy ngủ vài phút rồi mở lại app: kết nối lại ngay, danh sách cập nhật, cuộc gọi đang đổ chuông hiện ra.
  - Thanh trạng thái/điều hướng ở chế độ sáng và tối, trên màn gọi và màn xem ảnh.
  - Vuốt tắt app: không còn thông báo/đổ chuông (giới hạn đã biết, không có FCM).
- **Ghi chú cho bước sau:**
  - `AppLifecycle` (`lib/core/app_lifecycle.dart`): `foreground`, `resumed`; bỏ qua `inactive`. `RealtimeService.resume()`
    kết nối lại ngay nếu đang rớt (trả true thì `onConnected` sẽ tự tải lại).
  - `SessionScope` (bọc `HomePage` trong `AuthGate`) tạo `ForegroundSync` + `NotificationCenter`, xử lý bấm thông báo,
    hỏi quyền một lần. `CallController.requestAnswer/takeAnswerRequest/declineFromNotification`; `CallOverlay` trả lời
    bằng `answerIncomingCall(context)` từ Navigator riêng.
  - `AppNotifier` / `DeviceNotifier` (plugin `flutter_local_notifications` 23): kênh `messages`, `calls` (im lặng — chuông
    do ringer), id cuộc gọi = `1<<30 + callId`. Hai nút đều `showsUserInterface` (không dùng isolate nền).
  - `CallKeepAlive` / `CallKeepAliveSync` (main.dart) ↔ kênh `messenger_mini/call` ↔ `CallService.kt` (bắt lỗi khi Android
    từ chối khởi động, không crash).
  - Ký release: `android/key.properties` (mẫu `key.properties.example`), thiếu thì ký debug + cảnh báo. R8: `proguard-rules.pro`.
  - Test: `FakeNotifier`, `FakeCallKeepAlive` (`test/ui/notification_fakes.dart`); `pumpScreen(notificationsAsked:,
    notificationPermission:)`; `app.lifecycle.didChangeAppLifecycleState(...)` để giả lập vào nền.
  - Ảnh README: `mobile/docs/screenshots.png` (ghép từ golden).
  - `plan/P0-nen-tang.md` có thay đổi chưa commit (thêm ý `tool/run-devices.ps1`) không thuộc bước này — để nguyên.
