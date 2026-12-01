# P6 — Gọi nhóm, mời thêm người, tham gia giữa chừng

## Bối cảnh
Client Flutter Android ở `mobile/`; gọi 1-1 đã xong ở P5. Đọc `docs/VOICE_CALL.md` các mục
"Group calls" và "Catching up after being offline, and joining later",
**`mobile/plan/UI-GUIDE.md` mục 4.3, 4.5, 4.10**. Port logic từ
`frontend/src/features/call/components/CallProvider/CallProvider.tsx` và `AddPeopleModal`.
Không sửa backend.

## Việc cần làm
1. **Gọi trong nhóm:** `POST /api/v1/calls`, bỏ trống `calleeId`. Tối đa 8 người tính cả người gọi.
2. **Dựng lại trạng thái từ bất kỳ `CallEvent` nào** (`participants`: userId, username, displayName,
   avatarUrl, state `INVITED|JOINED|DECLINED|LEFT|MISSED`). Xử lý đủ:
   `PARTICIPANT_INVITED`, `PARTICIPANT_JOINED`, `PARTICIPANT_LEFT`, `PARTICIPANT_DECLINED`,
   `MEDIA_UPGRADED`, `CONVERSATION_CHANGED` (cuộc gọi 1-1 chuyển sang nhóm mới: cập nhật
   conversationId và danh sách hội thoại).
3. **Màn gọi nhóm** (UI-GUIDE 4.10): lưới theo số người (2 → 1×2, 3–4 → 2×2, 5–6 → 2×3, 7–8 → 2×4),
   viền primary cho người đang nói (audio volume indication), tên + mic tắt ở góc ô, người chưa vào hiện
   avatar mờ "Đang gọi…". Nút "Người tham gia" mở bottom sheet danh sách kèm trạng thái.
4. **Mời thêm:** nút "Thêm người" trên hàng điều khiển → màn chọn người (dùng lại từ P3) →
   `POST /api/v1/calls/{id}/invite` với `{userIds}` (tối đa 7). Chỉ người đang JOINED mới thấy nút.
5. **Thoại → video:** `POST /api/v1/calls/{id}/video`. Mỗi người tự bật camera.
6. **Tham gia giữa chừng** (UI-GUIDE 4.3, 4.5, 4.10): `joinable` từ `GET /api/v1/calls/active` →
   chip "● Đang gọi" ở dòng hội thoại và dải "Đang có cuộc gọi · Tham gia" dưới header chat.
   Bấm thì `POST /api/v1/calls/{id}/join` → token → join kênh.
   Gọi lại `/calls/active` khi STOMP kết nối lại, sau event thay đổi danh sách người, và khi nhận tin CALL.

## Giao diện
- Test chống overflow và ảnh chụp cho: lưới 2, 3, 5, 8 người; bottom sheet người tham gia; dải
  "Tham gia" trong chat; chip "Đang gọi" trong danh sách.
- Mở ảnh tự soát: ô lưới đều nhau, tên không tràn ô.

## Test
Unit test reducer trạng thái từ chuỗi `CallEvent` của nhóm: mời, vào, rời,
còn dưới 2 người thì ENDED, `CONVERSATION_CHANGED`; hàm chọn kích thước lưới theo số người.

## Hoàn thành khi
- `flutter analyze` sạch, `flutter test` pass, `flutter build apk --debug` thành công, đã tự soát ảnh.
- "Cần thử tay": nhóm 3 người (2 trình duyệt web + 1 app) — gọi nhóm, mời thêm, một người rời rồi vào lại,
  nâng lên video.
- Commit qua `safe-commit`.
