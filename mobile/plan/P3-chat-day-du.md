# P3 — Chat đầy đủ: phân trang, nhóm, tin CALL/SYSTEM

## Bối cảnh
Client Flutter Android ở `mobile/`; design system từ P1. Đọc trước: `AGENTS.md`, `mobile/README.md`,
`docs/REALTIME.md`, `docs/VOICE_CALL.md` (mục "Group chats" và "Call history in the chat"),
**`mobile/plan/UI-GUIDE.md` mục 4.3, 4.5, 4.6, 4.7, 4.8**. Không sửa backend.

Lấy logic bản web làm chuẩn: `frontend/src/features/chat/utils/conversationName.ts`,
`callMessage.ts`, `components/NewGroupModal`, `PeoplePicker`, `MessageList`.

## Việc cần làm
1. **Phân trang tin nhắn:** `GET /api/v1/conversations/{id}/messages?page=&size=` →
   `MessagePageResponse {messages, page, size, totalElements, totalPages, hasNext}`.
   Đọc `MessageService` để biết thứ tự sắp xếp. Kéo lên đầu thì tải trang tiếp (hiện spinner nhỏ ở đầu
   danh sách), giữ nguyên vị trí cuộn, khử trùng theo `id` với tin đến qua STOMP.
2. **Tạo nhóm** (UI-GUIDE 4.8): `POST /api/v1/conversations/group` với `{title?, memberIds}` (2–49 người khác).
   Mở từ nút ✎ ở tab Đoạn chat. Tìm người qua `GET /api/v1/users`, `GET /api/v1/users/search?q=`.
3. **Thêm thành viên:** `POST /api/v1/conversations/{id}/members` với `{userIds}`, dùng lại màn chọn người.
   Chỉ cho nhóm; chat 1-1 ẩn nút.
4. **Màn thông tin hội thoại** (UI-GUIDE 4.7): `GET /api/v1/conversations/{id}`; mở khi chạm header chat
   hoặc nút ⓘ. Danh sách thành viên có trạng thái online. Mục "Ảnh và file" để placeholder (P4 làm).
5. **Tên và avatar hội thoại:** port đúng `conversationName.ts`; nhóm dùng `AppGroupAvatar`.
6. **Chat nhóm** (UI-GUIDE 4.5): tên người gửi trên tin đầu nhóm (màu theo người), avatar ở tin cuối nhóm;
   typing hiện "An đang soạn tin…" (nhiều người: "An và 2 người khác…").
7. **Tin CALL** (UI-GUIDE 4.6): port `callMessage.ts` để hiển thị theo góc nhìn người xem
   (người gọi: "Cuộc gọi thoại · Không trả lời"; người nhận: "Cuộc gọi thoại bị nhỡ" màu đỏ; có thời lượng).
   Nút "Gọi lại" hiển thị nhưng disable (P5 nối vào). Tin SYSTEM căn giữa không bong bóng.
8. Tin IMAGE/FILE tạm hiện thẻ placeholder đúng khung UI-GUIDE 4.6 (P4 làm thật).

## Giao diện
- Test chống overflow và ảnh chụp cho: Tạo nhóm, Thông tin hội thoại (1-1 và nhóm), màn chat nhóm có đủ
  loại tin (text, CALL nhỡ/thành công, SYSTEM, placeholder ảnh/file), danh sách hội thoại có nhóm.
- Mở ảnh tự soát: bong bóng gộp đúng, tên người gửi không chồng lên avatar, thẻ CALL thẳng hàng.

## Test
Unit test `conversationName`, `callMessage` (đủ tổ hợp status × caller/callee × voice/video × group),
khử trùng khi gộp trang, logic gộp nhóm bong bóng.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, đã tự soát ảnh chụp.
- "Cần thử tay": tạo nhóm 3 người, chat qua lại với bản web, cuộn tải tin cũ.
- Commit qua `safe-commit`.
