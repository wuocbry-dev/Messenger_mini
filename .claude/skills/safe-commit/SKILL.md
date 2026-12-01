---
name: safe-commit
description: The only way to make a git commit in this repository. Use whenever you are about to commit (the user says commit / "commit đi" / "lưu lại", a step of /mobile-next finishes, or any task ends in a commit). Runs every test and check for the parts of the repo that changed, commits only when all are green, uses the wuocbry-dev git identity, and enforces the commit message rules (no agent/model names, no "feat(x):" style prefixes).
---

# safe-commit: test xanh hết mới commit

## Quy tắc bắt buộc
- **Chỉ commit khi mọi kiểm tra liên quan đều xanh.** Không có ngoại lệ "lỗi có sẵn từ trước".
  Nếu một kiểm tra đỏ vì lý do không liên quan, dừng và báo người dùng, không commit.
- **Tài khoản commit:** `user.name = wuocbry-dev`, `user.email = nguyenwuoc2004.dev@gmail.com`.
- **Message commit:**
  - Không chứa tên agent hay model: Claude, Anthropic, Opus, Sonnet, Haiku, Fable, GPT, Copilot, …
  - Không có dòng `Co-Authored-By` của agent, không có "Generated with …".
  - Không dùng kiểu conventional commit: **không** `feat:`, `fix(chat):`, `chore:`, `refactor(x)!:` …
  - Viết một dòng tiêu đề ngắn, câu thường, nói rõ thay đổi gì.
    Ví dụ: `Thêm upload ảnh và file cho app mobile`, `Sửa lỗi kết nối lại STOMP khi mở app`.
    Có thể thêm vài dòng mô tả sau một dòng trống.
- **Không bao giờ** dùng `--no-verify`, `--amend` lên commit đã có, hay `git push` (trừ khi người dùng bảo push).
- Không commit secret: `.env*` (trừ `*.example`), `key.properties`, keystore, `local.properties`,
  `.claude/settings.local.json`.

## Các bước
1. **Hook:** kiểm tra `git config core.hooksPath`. Nếu không phải `.githooks` thì chạy
   `git config core.hooksPath .githooks` (hook `commit-msg` chặn message sai quy tắc).
2. **Danh tính:** kiểm tra `git config user.name` và `git config user.email`.
   Nếu khác tài khoản trên thì commit bằng
   `git -c user.name=wuocbry-dev -c user.email=nguyenwuoc2004.dev@gmail.com commit ...`
   (không sửa config global của người dùng).
3. **Xem thay đổi:** `git status --porcelain` và `git diff --stat` (cả staged và chưa staged).
   Xác định khu vực bị thay đổi. Kiểm tra không có file secret trong danh sách.
4. **Chạy kiểm tra cho từng khu vực bị thay đổi:**

   | Khu vực | Lệnh (chạy trong thư mục đó) |
   |---|---|
   | `mobile/` (code, pubspec, android/) | `flutter analyze` → `flutter test` |
   | `backend/` | `./mvnw -q test` (PowerShell: `.\mvnw.cmd -q test`) |
   | `frontend/` | `npm run build` (gồm `tsc -b`) |

   - Nếu bước mobile có thay đổi ở `android/` hoặc `pubspec.yaml`, chạy thêm `flutter build apk --debug`.
   - Nếu chỉ thay đổi docs, `mobile/plan/`, `.claude/`, `.githooks/`: không có test code để chạy;
     vẫn chạy `flutter analyze` trong `mobile/` làm kiểm tra tối thiểu, và nói rõ với người dùng.
   - Chạy lệnh dài ở chế độ nền nếu cần, nhưng phải đợi có kết quả.
5. **Có lỗi:** sửa, rồi chạy lại **toàn bộ** các kiểm tra ở bước 4. Lặp đến khi xanh.
   Không sửa test cho "qua" bằng cách xóa hay bỏ qua assertion.
6. **Stage:** thêm đúng các file thuộc thay đổi này bằng đường dẫn cụ thể
   (tránh `git add -A` nếu có file lạ không liên quan; hỏi người dùng nếu không chắc).
7. **Commit** với message theo quy tắc trên. Dùng heredoc hoặc `-m` cho từng đoạn.
   Nếu hook `commit-msg` từ chối thì sửa message, **không** bỏ qua hook.
8. **Báo lại:** hash và tiêu đề commit, các lệnh kiểm tra đã chạy và kết quả
   (ví dụ `flutter analyze: No issues`, `flutter test: 31 passed`, `mvnw test: BUILD SUCCESS`).
