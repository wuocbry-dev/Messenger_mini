# Hướng dẫn giao diện app Flutter (UI Guide)

Mọi bước có làm giao diện **phải tuân theo file này**. Mục tiêu: app trông gọn, thoáng, nhất quán,
cùng nhận diện với bản web, và dễ dùng bằng một tay trên điện thoại.

Bản web là chuẩn về màu và cảm giác (`frontend/src/shared/styles/global.css`), nhưng bố cục mobile
theo thói quen của app nhắn tin trên Android, không sao chép bố cục desktop.

---

## 1. Nguyên tắc
1. **Nhất quán hơn sáng tạo.** Mọi màn dùng chung token và component ở `lib/shared/`. Không hard-code
   màu, cỡ chữ, khoảng cách, bo góc trong màn hình.
2. **Lưới 4/8dp.** Mọi khoảng cách là bội số của 4. Lề ngang màn hình 16dp.
3. **Phân cấp rõ.** Mỗi màn có một tiêu đề, một hành động chính nổi bật nhất; hành động phụ nhẹ hơn.
4. **Một tay.** Hành động thường dùng nằm ở nửa dưới (thanh tab, composer, nút gọi). Vùng chạm ≥ 48×48dp.
5. **Luôn có trạng thái.** Mỗi màn có đủ: đang tải (skeleton), rỗng, lỗi (có nút thử lại), mất kết nối.
6. **Không vỡ bố cục.** Không có lỗi overflow ở màn 360×640, chữ phóng to 130%, chế độ tối, bàn phím mở.
7. **Tiếng Việt thống nhất**, viết hoa chữ đầu câu, không để lộ chuỗi lỗi kỹ thuật cho người dùng.

## 2. Design tokens — `lib/shared/theme/`
Tạo `app_colors.dart`, `app_spacing.dart`, `app_radius.dart`, `app_text.dart`, `app_theme.dart`
(trả về `ThemeData` sáng và tối, Material 3). Truy cập màu qua `ThemeExtension` (ví dụ
`context.colors.textSecondary`) để màn hình không gọi `Color(0x...)`.

### Màu
| Token | Sáng | Tối | Dùng cho |
|---|---|---|---|
| primary | `#5B5BD6` | `#7C7CF0` | nút chính, bong bóng của mình, tab đang chọn |
| primaryPressed | `#4B4BC6` | `#6A6AE6` | trạng thái nhấn |
| primarySoft | `#EEEEFF` | `#25254A` | nền chip, nền icon, bong bóng người khác (tùy chọn) |
| accent | `#7C5CFC` | `#9B82FF` | điểm nhấn phụ, gradient màn gọi |
| bg | `#F7F8FC` | `#0F1117` | nền màn hình |
| surface | `#FFFFFF` | `#171A23` | thẻ, app bar, composer, bottom sheet |
| surfaceAlt | `#F1F2F7` | `#1F2330` | bong bóng người khác, ô tìm kiếm, ô nhập |
| border | `#E7E9F1` | `#2A2F3D` | viền 1px, đường chia |
| textPrimary | `#111827` | `#F3F4F6` | chữ chính |
| textSecondary | `#697386` | `#A3AAB8` | chữ phụ, preview tin |
| textMuted | `#98A2B3` | `#6B7280` | thời gian, placeholder |
| onPrimary | `#FFFFFF` | `#FFFFFF` | chữ trên nền primary |
| success / online | `#22C55E` | `#34D399` | chấm online, nút nghe máy |
| danger | `#EF4444` | `#F87171` | lỗi, cuộc gọi nhỡ, cúp máy, đăng xuất |
| warning | `#F59E0B` | `#FBBF24` | cảnh báo |

Gradient màn gọi: `#2B2A6B → #5B5BD6` (dọc), chữ trắng.

### Chữ
Font **Inter** (hỗ trợ tiếng Việt), bundle `.ttf` trong `assets/fonts/` (Regular 400, Medium 500,
SemiBold 600, Bold 700; giấy phép OFL). Nếu không lấy được font thì dùng Roboto mặc định, không chặn bước.

| Vai trò | Cỡ/dòng | Đậm | Dùng cho |
|---|---|---|---|
| display | 28/34 | 700 | tên app ở màn đăng nhập |
| headline | 22/28 | 700 | tiêu đề lớn của tab ("Đoạn chat") |
| title | 17/24 | 600 | tiêu đề app bar, tên trong header chat |
| subtitle | 15/20 | 600 | tên trong danh sách |
| body | 15/22 | 400 | nội dung bong bóng, đoạn văn |
| bodySmall | 13/18 | 400 | preview tin, trạng thái hoạt động |
| caption | 12/16 | 500 | thời gian, nhãn phụ, badge |
| button | 15/20 | 600 | chữ trên nút |

### Khoảng cách, bo góc, đổ bóng
- Spacing: `xs 4 · sm 8 · md 12 · lg 16 · xl 24 · xxl 32 · xxxl 48`.
- Radius: `sm 8` (chip nhỏ) · `md 12` (ô nhập, thẻ) · `lg 16` (ảnh, card lớn) ·
  `xl 20` (bong bóng, bottom sheet) · `pill 999` (ô tìm kiếm, nút tròn).
- Đổ bóng: hạn chế. Thẻ dùng viền `border` 1px; chỉ bottom sheet, FAB, ảnh PiP có bóng nhẹ.
- Icon: Material Symbols Rounded hoặc `Icons.*_rounded`, cỡ 24 (trong list 20).

## 3. Component dùng chung — `lib/shared/ui/`
Mỗi component có widget test riêng. Màn hình chỉ ghép component, không tự vẽ lại.

| Component | Quy cách |
|---|---|
| `AppAvatar` | cỡ 28/40/48/56/96/120; ảnh hoặc chữ cái đầu trên màu sinh từ tên (bảng 8 màu hài hòa với primary); chấm online 25% đường kính, viền 2px màu nền; `AppGroupAvatar` = 2 avatar chồng chéo |
| `AppButton` | biến thể `primary` (filled), `secondary` (tonal primarySoft), `text`, `danger`; cao 48, bo 12, full-width trong form; trạng thái loading (spinner 18 thay chữ, khóa bấm) và disabled |
| `AppIconButton` | vùng chạm 48, icon 24, có `tooltip`/semantics |
| `AppTextField` | nền surfaceAlt, không viền khi bình thường, viền primary 1.5 khi focus, bo 12, cao 52, icon đầu tùy chọn, dòng lỗi màu danger bên dưới, nút hiện/ẩn mật khẩu |
| `AppSearchField` | dạng pill cao 44, icon kính lúp, nút xóa khi có chữ |
| `SectionHeader` | caption in hoa nhẹ màu textSecondary, padding 16/8 |
| `ConversationTile`, `UserTile` | xem mục 4 |
| `UnreadBadge` | pill primary, chữ caption trắng, tối thiểu 20×20, "99+" |
| `EmptyState` | icon 32 trong vòng tròn primarySoft 72; tiêu đề subtitle; mô tả bodySmall; nút secondary tùy chọn; căn giữa, rộng tối đa 280 |
| `ErrorState` | như EmptyState, icon cảnh báo, nút "Thử lại" |
| `SkeletonList` | các dòng giả có shimmer nhẹ, đúng hình dạng tile thật (avatar tròn + 2 thanh) |
| `ConnectionBanner` | dải 28 dưới app bar, nền warning nhạt, chữ "Đang kết nối lại…", trượt vào/ra |
| `AppBottomSheet` | bo trên 20, thanh kéo 36×4, tiêu đề, danh sách hành động có icon |
| `ConfirmDialog` | tiêu đề, mô tả, nút hủy (text) + nút xác nhận (primary hoặc danger) |
| `AppSnack` | snackbar nổi (floating), bo 12, chỉ hiện câu tiếng Việt dễ hiểu |

Lỗi từ backend (`code` trong body lỗi) được map sang câu tiếng Việt ở một chỗ (`lib/shared/errors.dart`);
mã không biết thì hiện "Có lỗi xảy ra, vui lòng thử lại."

## 4. Bố cục từng màn

### 4.1 Đăng nhập / Đăng ký / Quên mật khẩu
```
┌──────────────────────────────┐
│                              │  khoảng trống ~12% chiều cao
│        [logo tròn 72]        │
│        Messenger Mini        │  display
│  Trò chuyện với bạn bè ngay  │  bodySmall, textSecondary
│                              │  32
│  [ Tên đăng nhập hoặc email ]│  AppTextField
│  [ Mật khẩu            👁 ] │  12
│               Quên mật khẩu? │  text button căn phải
│                              │  24
│  [        Đăng nhập        ] │  AppButton primary
│                              │
│  Chưa có tài khoản? Đăng ký  │  dính đáy, trong SafeArea
└──────────────────────────────┘
```
- Nội dung nằm trong `SingleChildScrollView`, rộng tối đa 420, căn giữa; mở bàn phím không overflow,
  nút chính vẫn cuộn tới được. `TextInputAction.next` / `done` để chuyển ô và gửi.
- Đăng ký: app bar có nút quay lại, 4 ô (Tên hiển thị, Tên đăng nhập, Email, Mật khẩu) có gợi ý ràng buộc.
- Quên / đặt lại mật khẩu: cùng khung, một mô tả ngắn ở trên form.

### 4.2 Khung chính (sau khi đăng nhập)
- `NavigationBar` dưới cùng, nhãn luôn hiện, cao 64:
  **Đoạn chat** (badge số hội thoại chưa đọc) · **Mọi người** · **Cuộc gọi** (thêm ở P5) · **Cài đặt**.
- Giữ trạng thái từng tab khi chuyển (`IndexedStack`). Mỗi tab tự có header riêng, không dùng chung một AppBar.

### 4.3 Tab Đoạn chat
```
┌──────────────────────────────┐
│ (av 32) Đoạn chat      [✎]  │  headline; nút tạo nhóm/soạn tin
│ ( 🔍 Tìm kiếm             ) │  AppSearchField, lề 16
│ ○ ○ ○ ○ ○  →                │  hàng "Đang hoạt động": avatar 56 + tên ngắn, cuộn ngang (ẩn nếu rỗng)
│──────────────────────────────│
│ (av56●) Tên người      14:05 │  subtitle  | caption
│         Bạn: Hẹn mai nhé  ●  │  bodySmall | chấm chưa đọc / avatar 16 đã xem
│ (av56 ) Nhóm đồ án       T3  │
│         An: Gửi file rồi     │
└──────────────────────────────┘
```
- `ConversationTile` cao 72, padding 16/8, không kẻ đường chia.
- Chưa đọc: tên và preview đậm (600), màu textPrimary, chấm primary 10dp bên phải.
- Preview 1 dòng, cắt "…": tin của mình bắt đầu "Bạn: "; ảnh "📷 Ảnh"; file "📎 tên"; cuộc gọi
  "📞 Cuộc gọi thoại"; đang gõ → "đang soạn tin…" màu primary, nghiêng.
- Kéo xuống để làm mới. Đang tải: `SkeletonList` 8 dòng. Rỗng: EmptyState "Chưa có cuộc trò chuyện"
  + nút "Tìm bạn bè" chuyển sang tab Mọi người.
- Nhấn giữ một dòng: bottom sheet (Xem thông tin…) — chỉ thêm hành động khi backend hỗ trợ.

### 4.4 Tab Mọi người
- Header "Mọi người" + `AppSearchField` (tìm khi gõ, debounce 300ms).
- `SectionHeader` "Đang hoạt động (n)" rồi "Tất cả".
- `UserTile` cao 64: avatar 48 có chấm online · tên (subtitle) · "Đang hoạt động" màu success
  hoặc "Hoạt động 5 phút trước" · bên phải `AppIconButton` nhắn tin (và gọi, từ P5).

### 4.5 Màn chat
```
┌──────────────────────────────┐
│ ←  (av40●) Tên người   📞 🎥 ⓘ│  title + bodySmall trạng thái
│ ░░░ Đang kết nối lại… ░░░░░░ │  ConnectionBanner khi mất kết nối
│            ─ Hôm nay 14:02 ─ │  chip ngày/giờ giữa (cách >30 phút hoặc khác ngày)
│ (av28) ╭───────────╮         │  người khác: trái, surfaceAlt
│        │ Chào bạn  │         │
│        ╰───────────╯         │
│              ╭────────────╮  │  của mình: phải, primary, chữ trắng
│              │ Chào, khỏe │  │
│              ╰────────────╯  │
│                     Đã xem ✓ │  chỉ dưới tin cuối của mình
│ (av28) ╭ • • • ╮             │  typing bubble
│──────────────────────────────│
│ [+]  ( Nhắn tin…        ) [➤]│  composer trong SafeArea
└──────────────────────────────┘
```
- Bong bóng: rộng tối đa 75%, padding 12/8, bo 20. Tin liên tiếp cùng người (cách < 2 phút) gộp nhóm:
  góc phía trong giữa nhóm bo 6, khoảng cách 2dp trong nhóm, 12dp giữa các nhóm.
- Avatar 28 chỉ ở tin cuối của nhóm bên trái; trong chat nhóm hiện tên người gửi (caption, màu theo
  người) phía trên tin đầu nhóm.
- Thời gian không gắn trên mọi bong bóng: chạm vào bong bóng để hiện/ẩn giờ bên dưới nó.
- Trạng thái tin cuối của mình: "Đang gửi…" → "Đã gửi" → "Đã nhận" → "Đã xem"; gửi lỗi thì icon đỏ
  + chạm để gửi lại.
- Emoji đơn lẻ (1–3 emoji) hiển thị cỡ lớn, không có nền bong bóng.
- Cuộn lên xa: nút tròn "↓" nổi góc phải trên composer, có badge số tin mới.
- Composer: nền surface, viền trên 1px; nút đính kèm (48) · ô nhập pill nhiều dòng (tối đa 5 dòng,
  sau đó cuộn) · nút gửi tròn 40 màu primary, chỉ bật khi có chữ. Mở bàn phím thì danh sách giữ ở đáy.
- Header: chạm vào avatar/tên mở màn thông tin hội thoại.

### 4.6 Các loại tin đặc biệt
- **Ảnh:** bo 16, rộng tối đa 240, giữ tỉ lệ (giới hạn cao 320), skeleton khi tải, đang upload thì
  phủ mờ + vòng tiến độ + nút hủy. Xem toàn màn: nền đen, zoom/kéo, nút đóng và tải về.
- **File:** thẻ trong bong bóng: icon theo loại (PDF/ZIP/TXT) trong ô primarySoft 40 · tên (cắt giữa) ·
  dung lượng · icon tải về.
- **Cuộc gọi (CALL):** thẻ cao ~56: icon tròn 36 (đỏ nếu nhỡ/không nghe), dòng chính "Cuộc gọi thoại" /
  "Cuộc gọi video bị nhỡ", dòng phụ thời lượng hoặc giờ; nút text "Gọi lại".
- **SYSTEM:** chữ caption textSecondary căn giữa, không bong bóng.

### 4.7 Thông tin hội thoại
- Avatar 96 giữa, tên (title), trạng thái; hàng 3 nút tròn 48 có nhãn: Gọi thoại · Gọi video · Thêm người
  (chỉ nhóm) / Trang cá nhân (1-1).
- Các mục dạng thẻ bo 12: "Thành viên (n)" (nhóm), "Ảnh và file đã chia sẻ" (lưới 3 cột ảnh vuông,
  tab Ảnh / File).

### 4.8 Tạo nhóm / Thêm thành viên
- Màn toàn trang: ô "Tên nhóm (không bắt buộc)", hàng chip người đã chọn (có nút ×) cuộn ngang,
  `AppSearchField`, danh sách `UserTile` có checkbox tròn bên phải.
- Nút "Tạo nhóm (n)" ở đáy, chỉ bật khi chọn ≥ 2 người.

### 4.9 Cài đặt
```
┌──────────────────────────────┐
│ Cài đặt                      │  headline
│ ┌──────────────────────────┐ │
│ │ (av72) Tên hiển thị    › │ │  thẻ hồ sơ, chạm để sửa
│ │        @username · email │ │
│ └──────────────────────────┘ │
│ TÀI KHOẢN                    │  SectionHeader
│ ┌ Sửa hồ sơ               › ┐│  nhóm dòng trong thẻ bo 12
│ └ Đổi mật khẩu            › ┘│
│ ỨNG DỤNG                     │
│ ┌ Thông báo             [●] ┐│
│ │ Giao diện   Theo hệ thống › ││  Sáng / Tối / Theo hệ thống
│ └ Phiên bản           1.0.0  ┘│
│ [        Đăng xuất         ] │  danger, có ConfirmDialog
└──────────────────────────────┘
```
- Sửa hồ sơ: avatar 96 có nút camera nhỏ chồng góc → bottom sheet "Chụp ảnh / Chọn từ thư viện / Gỡ ảnh";
  ô tên hiển thị; nút "Lưu" chỉ bật khi có thay đổi.

### 4.10 Cuộc gọi
- **Cuộc gọi đến (toàn màn):** nền gradient gọi; avatar 120 có 2 vòng sóng lan nhẹ; tên (headline trắng);
  "Cuộc gọi thoại đến…"; đáy: nút Từ chối (tròn 72, danger, trái) và Nghe (tròn 72, success, phải), nhãn dưới nút.
- **Đang gọi thoại:** cùng nền; avatar 120 + tên + đồng hồ 1/3 trên; hàng điều khiển đáy:
  Mic · Loa · Camera · Thêm người (tròn 56, nền trắng 15%) và Kết thúc (tròn 64, danger). Nút đang bật
  thì nền trắng, icon tối.
- **Gọi video:** video người kia toàn màn (cover); video của mình khung 100×150 bo 12 góc trên phải,
  kéo được sang 4 góc; chạm màn để ẩn/hiện thanh điều khiển (tự ẩn sau 4 giây).
- **Gọi nhóm:** lưới ô bo 16, khoảng cách 8: 2 người → 1 cột 2 hàng; 3–4 → 2×2; 5–6 → 2×3; 7–8 → 2×4.
  Ô đang nói có viền primary 2px; tên + icon mic tắt ở góc dưới trái; người chưa vào hiện avatar mờ "Đang gọi…".
- **Tab Cuộc gọi:** nhóm theo "Hôm nay / Hôm qua / Trước đó"; dòng: avatar 48 · tên (đỏ nếu nhỡ) ·
  icon ↙/↗ + "Thoại/Video · 3 phút" · giờ · nút gọi lại bên phải.
- **Đang có cuộc gọi trong hội thoại:** dải xanh dưới header chat "Đang có cuộc gọi · Tham gia"; trong
  danh sách, chip nhỏ "● Đang gọi" ở dòng hội thoại.

## 5. Chuyển động
- Thời lượng 150–250ms, đường cong `Curves.easeOutCubic`. Chuyển trang theo mặc định Material của Android.
- Tin mới: fade + trượt lên 8dp. Typing: 3 chấm nhấp nhô. Không dùng hiệu ứng nặng hoặc kéo dài.

## 6. Khả năng truy cập và kích thước
- Tương phản chữ ≥ 4.5:1 ở cả sáng và tối.
- Mọi `IconButton` có `tooltip` / `Semantics(label:)` tiếng Việt.
- Hỗ trợ cỡ chữ hệ thống đến 130% không vỡ bố cục (dùng `maxLines` + `ellipsis`, không cố định chiều cao chứa chữ).
- `SafeArea` cho phần đáy (composer, nút) và phần tai thỏ.
- Chế độ giao diện: Sáng / Tối / Theo hệ thống (mặc định theo hệ thống), lưu bằng `shared_preferences`.

## 7. Kiểm tra giao diện (bắt buộc ở mọi bước có UI)
1. **Test chống vỡ bố cục** (`mobile/test/ui/`, chạy trong `flutter test`): mỗi màn mới hoặc đã sửa được
   pump với dữ liệu giả ở 3 cấu hình — 360×640 sáng, 411×891 tối, 360×640 chữ 130% — và kiểm tra
   `tester.takeException()` là null (không overflow), các phần tử chính tìm thấy được.
2. **Ảnh chụp màn hình để tự soát** (`mobile/screenshot_test/`, không nằm trong `flutter test` mặc định):
   golden test render từng màn với dữ liệu giả, nạp font thật (Inter + MaterialIcons) để chữ đọc được,
   kích thước 411×891, sáng và tối. Chạy:
   `flutter test screenshot_test --update-goldens`
   Ảnh xuất vào `mobile/screenshot_test/goldens/` (đã gitignore). Agent **mở từng ảnh để xem lại** và sửa
   khi thấy lệch lề, chữ bị cắt, khoảng cách không đều, màu sai token, rồi chụp lại.
3. Nếu có emulator/máy thật đang kết nối (`flutter devices`), ghi vào "Cần thử tay" danh sách màn cần
   người dùng xem trực tiếp.
