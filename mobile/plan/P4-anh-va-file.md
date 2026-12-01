# P4 — Gửi và xem ảnh, file (Cloudflare R2)

## Bối cảnh
Client Flutter Android ở `mobile/`. Đọc trước: `AGENTS.md`, `docs/STORAGE.md`, `mobile/README.md`,
**`mobile/plan/UI-GUIDE.md` mục 4.5, 4.6, 4.7**. Dùng lại upload service trong `lib/features/file/`
(làm ở P2). Không sửa backend.

Bản web để tham khảo: `MessageInput.tsx`, `MessageList.tsx`, `ImageLightbox`,
`SharedMediaDrawer`, `frontend/src/shared/utils/openResolvedUrl.ts`.

## Việc cần làm
1. **Nút đính kèm [+]** ở composer mở `AppBottomSheet`: "Ảnh từ thư viện", "Chụp ảnh" (`image_picker`),
   "Tệp" (`file_picker`). Kiểm tra mime type và kích thước như P2, lỗi hiện bằng `AppSnack`.
2. **Gửi:** upload → `fileId` → `POST /api/v1/conversations/{id}/attachments` với
   `{conversationId, fileId, type: "IMAGE"|"FILE", content?: caption}`.
   Trong lúc upload hiện bong bóng tạm có tiến độ, có thể hủy hoặc thử lại.
   Tin chính thức về qua `/user/queue/messages`; khử trùng với bong bóng tạm.
3. **Lấy URL hiển thị:** `MessageResponse.attachments` là `MessageAttachmentResponse
   {id, fileId, attachmentType, mimeType, originalName, sizeBytes}`. URL lấy qua
   `GET /api/v1/files/{fileId}/download` → `FileResponse.downloadUrl` (presigned, hết hạn sau
   `downloadUrlExpiresInSeconds`). Cache trong bộ nhớ có thời hạn, hết hạn thì lấy lại.
   **Không lưu URL xuống máy.**
4. **Ảnh** (UI-GUIDE 4.6): bo 16, rộng tối đa 240, giữ tỉ lệ, skeleton khi tải; chạm mở màn xem toàn màn
   (nền đen, zoom/kéo bằng `InteractiveViewer`, nút đóng và tải về).
5. **File** (UI-GUIDE 4.6): thẻ icon theo loại, tên cắt giữa, dung lượng; chạm để tải về thư mục của app
   rồi mở bằng app ngoài; đang tải hiện tiến độ trên thẻ.
6. **Ảnh và file đã chia sẻ** trong Thông tin hội thoại (UI-GUIDE 4.7): tab Ảnh (lưới 3 cột vuông) / File
   (danh sách). Xem bản web lấy dữ liệu thế nào rồi làm tương tự.
7. **Preview tin cuối** trong danh sách hội thoại: "📷 Ảnh" / "📎 <tên file>".

## Giao diện
- Test chống overflow và ảnh chụp cho: bottom sheet đính kèm, chat có ảnh dọc/ngang/đang upload, thẻ file
  tên rất dài, màn xem ảnh, màn Ảnh và file đã chia sẻ (có dữ liệu và rỗng).
- Mở ảnh tự soát: ảnh không tràn bong bóng, thẻ file không vỡ khi tên dài.

## Test
Unit test cache URL (hết hạn thì gọi lại), validate mime/size, map type IMAGE/FILE, khử trùng bong bóng tạm.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, đã tự soát ảnh chụp.
- "Cần thử tay": gửi ảnh và PDF từ app, xem trên web; ảnh gửi từ web xem được trên app.
- Commit qua `safe-commit`.
