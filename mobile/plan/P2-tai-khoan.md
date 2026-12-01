# P2 — Tài khoản: quên/đặt lại mật khẩu, sửa hồ sơ, avatar

## Bối cảnh
Client Flutter Android ở `mobile/`; design system đã có từ P1. Đọc trước: `AGENTS.md`,
`mobile/README.md`, `docs/STORAGE.md`, **`mobile/plan/UI-GUIDE.md` mục 4.1 và 4.9**.
Dùng đúng contract backend hiện có, không sửa backend. Giữ `provider` + `ChangeNotifier`,
cấu trúc `lib/core`, `lib/features/<feature>`, `lib/shared`. Chỉ dùng component trong `lib/shared/ui/`.

Bản web để tham khảo: `frontend/src/features/auth/`,
`frontend/src/features/user/pages/SettingsPage.tsx`, `frontend/src/shared/api/upload.ts`.

## Việc cần làm
1. **Quên mật khẩu:** `POST /api/v1/auth/password/forgot` với `{email}`.
   Luôn hiện thông báo trung tính ("nếu email tồn tại thì đã gửi"), không tiết lộ email có tồn tại hay không.
2. **Đặt lại mật khẩu:** `POST /api/v1/auth/password/reset` với `{token, newPassword}` (8–72 ký tự).
   Người dùng dán token từ email. Link "Tôi đã có mã" ở màn quên mật khẩu. Thành công thì quay về đăng nhập
   với snackbar xác nhận.
3. **Upload file dùng chung** (P4 dùng lại), đặt ở `lib/features/file/`:
   - `POST /api/v1/files` với `{originalName, mimeType, sizeBytes, checksumSha256: null}`
     → `UploadFileResponse {fileId, objectKey, uploadUrl, uploadUrlExpiresInSeconds, ...}`.
   - `PUT` bytes lên `uploadUrl`, header `Content-Type` đúng mimeType, **không** gửi `Authorization`.
   - Chỉ cho: `image/jpeg`, `image/png`, `image/gif`, `image/webp`, `application/pdf`,
     `text/plain`, `application/zip`. Đọc giới hạn kích thước từ backend (`FileService` /
     `application.yml`) và báo lỗi trước khi upload.
   - Có callback tiến độ upload.
4. **Sửa hồ sơ** (UI-GUIDE 4.9): avatar 96 có nút camera → bottom sheet
   "Chụp ảnh / Chọn từ thư viện / Gỡ ảnh"; ô tên hiển thị (1–100 ký tự); nút "Lưu" chỉ bật khi có thay đổi,
   có trạng thái loading. Lưu = upload ảnh (nếu có) → `PATCH /api/v1/users/me/profile`
   `{displayName, avatarObjectKey}`; gỡ ảnh gửi `avatarObjectKey = ""`.
5. **Hiển thị avatar** từ `UserResponse.avatarUrl` (presigned, ngắn hạn) trong `AppAvatar`. Không lưu URL
   xuống máy. Ảnh lỗi thì tải lại user để lấy URL mới; không có ảnh thì chữ cái đầu.
6. Trong Cài đặt, hiện dòng "Sửa hồ sơ" và "Đổi mật khẩu" (đổi mật khẩu = luồng quên/đặt lại với email
   của mình điền sẵn, vì backend chưa có API đổi mật khẩu trực tiếp).
7. Quyền Android 13+: ưu tiên photo picker (không cần quyền đọc ảnh); khai báo `CAMERA` để chụp.

## Giao diện
- Quên/đặt lại mật khẩu dùng cùng khung với đăng nhập (UI-GUIDE 4.1).
- Thêm test chống overflow (`test/ui/`) và ảnh chụp (`screenshot_test/`) cho: Quên mật khẩu,
  Đặt lại mật khẩu, Sửa hồ sơ, bottom sheet chọn ảnh. Mở ảnh tự soát và sửa.

## Test
- Unit test upload service (mock http): thứ tự request, header, xử lý lỗi PUT.
- Validate form đặt lại mật khẩu; nút "Lưu" chỉ bật khi có thay đổi.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass.
- Đã tự soát ảnh chụp các màn mới.
- "Cần thử tay": đổi avatar trên app rồi xem trên web; nhận email đặt lại mật khẩu.
- Cập nhật `mobile/README.md`. Commit qua `safe-commit`.
