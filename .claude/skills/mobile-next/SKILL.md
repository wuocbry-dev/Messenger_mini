---
name: mobile-next
description: Run the next step of the Flutter Android roadmap in mobile/plan/. Use when the user types /mobile-next, or asks to continue / run the next step / "làm bước tiếp" / "chạy bước tiếp theo" of the mobile (Flutter) plan. Reads mobile/plan/PROGRESS.md, resumes or starts the first unfinished step, keeps the progress log updated, and ends with the safe-commit skill.
---

# mobile-next: chạy bước tiếp theo của lộ trình Flutter

Lộ trình nằm ở `mobile/plan/`:
- `PROGRESS.md`: bảng trạng thái và nhật ký. Đây là nguồn sự thật về việc đã làm tới đâu.
- `P0-*.md` … `P7-*.md`: đặc tả từng bước (không sửa nội dung đặc tả, trừ khi người dùng yêu cầu).
- `UI-GUIDE.md`: chuẩn giao diện (token, component, bố cục từng màn, cách tự soát). Bắt buộc với mọi
  bước có giao diện.

Mỗi lần chạy skill này chỉ làm **một bước**. Xong bước thì dừng, không tự chuyển sang bước sau.

## 1. Chọn bước
1. Đọc `mobile/plan/PROGRESS.md`.
2. Nếu có bước `Đang làm`: đó là bước cần làm tiếp. Đọc mục nhật ký của bước đó
   ("Đã xong", "Đang dở") và `git status` để biết phần nào đã có, **không làm lại từ đầu**.
3. Nếu không: chọn bước đầu tiên có trạng thái `Chưa làm`.
4. Nếu tất cả đã `Xong`: báo cho người dùng và dừng.
5. Nếu người dùng chỉ định bước (ví dụ `/mobile-next P3`): chỉ làm bước đó khi các bước trước đã `Xong`;
   nếu chưa thì hỏi lại.

Nói cho người dùng một dòng: đang làm bước nào, mới bắt đầu hay làm tiếp.

## 2. Chuẩn bị
1. Đọc file đặc tả của bước, `AGENTS.md`, `mobile/README.md`, các docs mà file bước yêu cầu, và
   các mục của `mobile/plan/UI-GUIDE.md` mà bước nhắc tới (bước P1 và P7: đọc toàn bộ).
2. Đọc mục "Ghi chú cho bước sau" của các bước trước trong `PROGRESS.md`.
3. Nếu bước đang `Chưa làm`: đổi thành `Đang làm` trong bảng, thay "_Chưa bắt đầu._"
   trong mục nhật ký bằng khung:
   ```
   - **Bắt đầu:** <YYYY-MM-DD>
   - **Đã xong:**
   - **Đang dở:**
   - **Kết quả kiểm tra:**
   - **Soát giao diện:**
   - **Cần thử tay:**
   - **Ghi chú cho bước sau:**
   ```

## 3. Làm việc
- Làm lần lượt các việc đánh số trong file bước.
- **Sau mỗi việc xong**, cập nhật ngay "Đã xong" (thêm số thứ tự) và "Đang dở" trong `PROGRESS.md`.
  Mục đích: nếu session bị ngắt giữa chừng, lần chạy sau biết chính xác chỗ dừng.
- Tuân thủ `AGENTS.md`: không sửa backend, không đổi stack, không thêm công nghệ lớn
  (FCM, Firebase, Redis, …) khi chưa được người dùng duyệt. Không đưa secret vào app.
- Gặp quyết định thuộc về người dùng (đổi phạm vi, thêm công nghệ, sửa backend) thì dừng và hỏi.

## 4. Kiểm tra
Chạy trong `mobile/`:
- `flutter analyze`
- `flutter test`
- `flutter build apk --debug` (nếu file bước yêu cầu build)

Ghi kết quả thật vào "Kết quả kiểm tra" (ví dụ `flutter test: 24 passed`).
Có lỗi thì sửa rồi chạy lại. **Không** đánh dấu xong, không commit khi còn đỏ.

**Soát giao diện** (bước có UI, theo UI-GUIDE mục 7):
1. Test chống overflow trong `test/ui/` cho mọi màn mới/sửa ở 3 cấu hình phải pass.
2. Chạy `flutter test screenshot_test --update-goldens`, rồi **mở từng ảnh PNG** trong
   `screenshot_test/goldens/` bằng công cụ đọc ảnh để tự xem.
3. Đối chiếu với UI-GUIDE: lề 16, khoảng cách theo lưới 4/8, chữ không bị cắt, màu đúng token, căn hàng,
   phân cấp rõ, chế độ tối dễ đọc, có trạng thái tải/rỗng/lỗi. Thấy chỗ xấu hoặc lệch thì sửa và chụp lại.
4. Ghi vào "Soát giao diện": đã chụp những màn nào, đã sửa gì. Không viết "đẹp rồi" nếu chưa mở ảnh.

Những gì không tự kiểm chứng được (gọi thật giữa 2 máy, máy thật, VPS) thì ghi vào "Cần thử tay".
Không được nói là đã thử nếu chưa thử.

## 5. Kết thúc bước
1. Trong `PROGRESS.md`: đổi trạng thái thành `Xong`, điền "Ngày xong", điền cột "Commit"
   bằng dòng tiêu đề commit sắp dùng, viết "Ghi chú cho bước sau".
2. Gọi skill `safe-commit` để commit (nó chạy lại toàn bộ kiểm tra; chỉ commit khi xanh).
   `PROGRESS.md` được commit cùng code của bước.
3. Báo lại cho người dùng: đã làm gì, kết quả kiểm tra, danh sách "Cần thử tay",
   và bước tiếp theo là gì (chạy `/mobile-next` để làm tiếp).
