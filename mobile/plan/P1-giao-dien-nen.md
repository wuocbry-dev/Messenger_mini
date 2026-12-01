# P1 — Giao diện nền: design system và làm lại bố cục các màn đang có

## Bối cảnh
Client Flutter Android ở `mobile/` đã chạy được (P0) nhưng giao diện còn sơ sài: màu xanh Messenger
`#0084FF` khác nhận diện bản web, các màn tự vẽ, chưa có skeleton/empty/error thống nhất.

Đọc trước: **`mobile/plan/UI-GUIDE.md` (bắt buộc, đọc hết)**, `AGENTS.md`, `mobile/README.md`,
`frontend/src/shared/styles/global.css`. Không sửa backend. Không đổi logic dữ liệu (ApiClient,
RealtimeService, ChatStore) trừ khi cần để hiển thị.

## Mục tiêu
Xây design system theo UI-GUIDE và làm lại toàn bộ màn hình hiện có cho đẹp, gọn, sắp xếp hợp lý.
Các bước sau chỉ việc dùng lại component.

## Việc cần làm
1. **Tokens và theme** (`lib/shared/theme/`) theo UI-GUIDE mục 2: màu sáng/tối qua `ThemeExtension`,
   thang chữ, spacing, radius; `ThemeData` Material 3 cho sáng và tối (app bar, navigation bar,
   input, button, snackbar, bottom sheet, dialog, divider đều lấy từ token). Bỏ `kBrandColor` cũ.
2. **Font Inter** bundle trong `assets/fonts/` (400/500/600/700), khai báo trong `pubspec.yaml`.
   Không tải được thì dùng Roboto và ghi lại trong nhật ký.
3. **Component dùng chung** (`lib/shared/ui/`) theo UI-GUIDE mục 3: `AppAvatar`, `AppGroupAvatar`,
   `AppButton`, `AppIconButton`, `AppTextField`, `AppSearchField`, `SectionHeader`, `UnreadBadge`,
   `EmptyState`, `ErrorState`, `SkeletonList`, `ConnectionBanner`, `AppBottomSheet`, `ConfirmDialog`,
   `AppSnack`. Thêm `lib/shared/errors.dart` map mã lỗi backend → câu tiếng Việt.
   Chuyển các helper hiện có trong `lib/shared/widgets.dart` sang chỗ mới (giữ các hàm định dạng thời gian).
4. **Làm lại các màn** theo UI-GUIDE mục 4:
   - Đăng nhập, Đăng ký (4.1) — có hiện/ẩn mật khẩu, chuyển ô bằng bàn phím, không overflow khi mở bàn phím.
   - Màn khởi động / offline của `AuthGate` (logo giữa, ErrorState có "Thử lại").
   - Khung chính (4.2): `NavigationBar` 3 tab **Đoạn chat · Mọi người · Cài đặt** (tab Cuộc gọi thêm ở P5),
     `IndexedStack`, badge số hội thoại chưa đọc.
   - Tab Đoạn chat (4.3): header lớn, ô tìm kiếm lọc theo tên, hàng "Đang hoạt động", `ConversationTile`,
     kéo để làm mới, skeleton, empty state.
   - Tab Mọi người (4.4): tìm kiếm, phân mục "Đang hoạt động" / "Tất cả", `UserTile`.
   - Màn chat (4.5): header có avatar + trạng thái, `ConnectionBanner`, bong bóng gộp nhóm, chip ngày,
     chạm để xem giờ, trạng thái tin cuối, typing bubble 3 chấm, nút cuộn xuống có badge, composer mới.
   - Cài đặt (4.9): đổi tab "Cá nhân" thành "Cài đặt" với thẻ hồ sơ, các nhóm dòng, chọn giao diện
     Sáng/Tối/Theo hệ thống (lưu `shared_preferences`), Đăng xuất có xác nhận. Các dòng chưa có chức năng
     (Đổi mật khẩu, Thông báo) để ẩn — P2 và P7 sẽ thêm.
5. **Kiểm tra giao diện** theo UI-GUIDE mục 7:
   - `mobile/test/ui/`: test chống overflow cho mọi màn ở trên, 3 cấu hình (360×640 sáng, 411×891 tối,
     360×640 chữ 130%). Tạo sẵn helper dùng chung (`pumpScreen(...)`) để các bước sau dùng lại.
   - `mobile/screenshot_test/`: harness chụp màn hình (nạp font thật, dữ liệu giả, sáng + tối);
     thêm `mobile/screenshot_test/goldens/` vào `.gitignore`. Chạy, **mở từng ảnh xem lại**, sửa đến khi đẹp.
6. Cập nhật `mobile/README.md`: cấu trúc `lib/shared/theme`, `lib/shared/ui`, cách chạy screenshot test.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass (gồm test UI), `flutter build apk --debug` thành công.
- Không còn màu/cỡ chữ/khoảng cách hard-code trong các màn (`grep "Color(0x" lib/features` không ra kết quả).
- Đã chụp và tự soát ảnh màn hình sáng + tối của tất cả các màn trên; ghi trong nhật ký đã sửa những gì sau khi soát.
- "Cần thử tay": xem các màn trên emulator/máy thật, thử bàn phím và chế độ tối.
- Commit qua `safe-commit`.
