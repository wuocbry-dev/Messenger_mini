# Messenger Mini — Flutter (Android)

Mobile client for Messenger Mini. It uses the same Spring Boot backend as the
web frontend: REST under `/api/v1` and native WebSocket/STOMP at `/ws`.

## Features

- Register, login, logout; JWT access + refresh tokens kept in secure storage,
  refreshed automatically on a 401 and before each WebSocket connect.
- Conversation list with last message, unread dot, typing and online state.
- People tab (`GET /api/v1/users`) with search; tap someone to open a direct chat.
- Realtime chat over STOMP (`/app/chat.send`), with REST fallback while the
  socket is reconnecting.
- Typing indicator (`/app/typing`), delivered/read receipts (`/app/receipts.mark`),
  presence (`/user/queue/presence`).
- Forgot / reset password: request the email link, then paste the link (or
  its token) and choose a new password. "Đổi mật khẩu" in Settings uses the
  same flow with your email filled in and signs you out afterwards (the
  backend revokes every session on a reset).
- Edit profile: display name and avatar (take a photo, pick from the gallery,
  or remove it). Photos go straight to R2 through a presigned URL; only the
  object key is sent to the backend.
- Settings: profile card, edit profile, change password, light / dark / system
  theme (saved on the device), sign out with confirmation.

- Groups: create one from ✎ → "Tạo nhóm mới" (2–49 other people, optional
  name), add people from the conversation info page. Group chats show the
  sender's name and avatar per run of messages and who is typing.
- Conversation info: members with online state; shared media comes in P4.
- Call history: finished calls show as cards worded for the viewer ("Cuộc gọi
  thoại bị nhỡ" in red for the callee, "Không trả lời" for the caller).
- Older messages load page by page when you scroll up.

- Images and files: [+] in the composer sends a photo (gallery or camera) or
  a file (PDF, TXT, ZIP, images; up to 50 MB). The bubble shows upload
  progress with cancel / retry. Pictures show inline (tap for a full-screen
  viewer with zoom and download); files download into the app's folder and
  open in another app. Conversation info lists shared photos and files.

- 1-to-1 voice and video calls (Agora): from the chat header, People, the
  conversation info page, a CALL card ("Gọi lại") or the Calls tab. Incoming
  calls ring (ringtone + vibration) on a full-screen page; in a call: mute,
  speaker, camera (turns a voice call into video), switch camera, end. Back
  minimizes the call to a bar on top of the app. A call still ringing after
  reconnecting shows up. The Calls tab lists history by day with call back.

- Group calls (up to 8 people): the call buttons of a group chat ring every
  member. The call screen is a grid (2 → 1×2, 3–4 → 2×2, 5–6 → 2×3,
  7–8 → 2×4) with the speaker outlined, mic-off icons, and people still being
  rung dimmed ("Đang gọi…"); "Người tham gia" opens a sheet with everyone's
  state. Someone in the call can "Thêm người" (in a 1-to-1 call this creates a
  new group chat). Running calls I can join show "● Đang gọi" in the chat list
  and a "Đang có cuộc gọi · Tham gia" strip in the chat.

## Layout

```text
lib/
  core/          config, models, REST client, STOMP realtime service
  features/
    auth/        AuthController, login / register, forgot / reset password
    chat/        ChatStore (shared chat state), chat page, message widgets and
                 cards (call / file / image), conversation info, people picker
                 (new group, add members), chat_text.dart (call wording,
                 typing label, previews, page merge)
    home/        shell with tabs: chats, people
    file/        UploadService: POST /files then PUT to the presigned R2 URL;
                 MediaRepository: download URLs (memory cache until expiry),
                 downloads into the app folder, open in another app
    user/        edit profile page, camera / photo picker wrapper
    call/        CallController (state machine, above the Navigator), CallApi,
                 CallMedia (AgoraCallMedia), ringer + permissions, call
                 screens / overlay / minimized bar, group grid and
                 participants sheet (group_call.dart), Calls tab
    settings/    settings tab (profile card, account, theme, sign out)
  shared/
    theme/       design tokens: colors (light/dark), spacing, radius, type
                 scale, Material 3 ThemeData, ThemeController (saved choice)
    ui/          shared widgets: AppAvatar, AppButton, AppTextField,
                 AppSearchField, EmptyState, ErrorState, SkeletonList,
                 ConnectionBanner, AppBottomSheet, ConfirmDialog, AppSnack,
                 ConversationTile, UserTile, ... (import `shared/ui/ui.dart`)
    errors.dart  backend error code -> Vietnamese sentence
    format.dart  time and text helpers
assets/fonts/    Inter 400/500/600/700 (SIL OFL, see Inter-OFL.txt)
```

Screens only compose widgets from `shared/ui` and read colors with
`context.colors` and text styles from `AppText`; they never hard-code colors,
font sizes or spacing. The rules live in `plan/UI-GUIDE.md`.

## Run locally

Start MySQL and the backend first (see the root README) so it listens on
`localhost:8080` of your computer. Then, from this folder:

```powershell
flutter pub get
```

### Android emulator

The emulator reaches the computer's `localhost` as `10.0.2.2`, which is the
app's default API URL, so nothing else is needed:

```powershell
flutter run
```

### Physical phone (USB)

1. Enable Developer options and USB debugging on the phone, plug it in and
   accept the prompt. `adb devices` should list it as `device`.
2. Forward the phone's port 8080 to the computer over USB:

   ```powershell
   adb reverse tcp:8080 tcp:8080
   ```

3. Run the app against `localhost` (which now means the computer):

   ```powershell
   flutter run --dart-define=API_URL=http://localhost:8080
   ```

`adb reverse` is lost when the cable is unplugged or adb restarts; run it again
before the next `flutter run`. With both an emulator and a phone connected, add
`-d <device id>` to `adb` (`adb -s <id> reverse ...`) and `flutter run`.

Do not point the app at the computer's LAN IP (`http://192.168.x.x:8080`):
plain HTTP to other hosts is blocked on purpose, see below.

### Other backends

Point the app at another backend with a build-time define:

```powershell
flutter run --dart-define=API_URL=https://chat.example.com
```

Plain HTTP is allowed only for `10.0.2.2`, `localhost` and `127.0.0.1`
(`android/app/src/main/res/xml/network_security_config.xml`); any other host
must use HTTPS.

## Permissions

- `INTERNET`.
- `CAMERA`, when taking a photo or starting / answering a video call.
- `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_CONNECT` for calls, asked
  right before a call; refusing the microphone shows a dialog with a button to
  the system settings. `VIBRATE` for ringing. Agora's `READ_PHONE_STATE` is
  removed in the manifest.
- No storage permission: files are picked with the system picker and saved in
  the app's own folder (`open_filex`'s media permissions are removed in the
  manifest).
- Picking from the gallery uses the Android photo picker (Android 13+, or the
  Google Play backport), which needs no storage permission.

## Checks

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

`flutter test` includes `test/ui/`: every screen is pumped with fake data from
`test/ui/fake_backend.dart` at 360x640 light, 411x891 dark and 360x640 with
130% text, and must not overflow. Use `pumpScreen(...)` / `screenTest(...)`
from `test/ui/harness.dart` for new screens.

### Screenshots for review

```powershell
flutter test screenshot_test --update-goldens
```

Renders every screen at 411x891 in light and dark with the real Inter and
Material icon fonts into `screenshot_test/goldens/` (git-ignored). Open the
PNGs and check margins, spacing, clipped text and colors. Emoji show as
"NO GLYPH" boxes there because the test renderer has no emoji font; they are
fine on a device.

## Build notes

- `android/app/build.gradle.kts` compiles against SDK 37 (`permission_handler`
  needs it); `android/build.gradle.kts` sets `compileSdkVersion` / `minSdkVersion`
  on the root project for older plugins such as `agora_rtc_engine`.
- The Agora SDK makes the debug APK large (all CPU types). For a release, build
  per ABI: `flutter build apk --release --split-per-abi`.

## Troubleshooting

- `Error initializing DevFS ... Lost connection to device` right after the app
  starts: the app is usually still running; only the debug connection dropped
  (common on a slow emulator). Run `flutter run` again, or `flutter attach` to
  reconnect. If it keeps happening: `adb kill-server; adb start-server`, or cold
  boot the emulator.
- Login says it cannot reach the server: check the backend is up, and on a
  phone that `adb reverse tcp:8080 tcp:8080` was run after plugging in.

## Notes

- Uploads: allowed types and the 50 MB limit mirror the backend
  (`UploadFileRequest.ALLOWED_MIME_TYPES`, `FileService.MAX_FILE_SIZE_BYTES`)
  and are checked before any request. Avatars are resized to 1024 px.
- Avatar URLs are short-lived presigned URLs. They are never stored; when one
  fails to load the app fetches the user (or the lists) again, at most once a
  minute.
- Calls: the caller asks for the Agora token right after `POST /calls`, the
  callee only after accepting (the backend refuses earlier). The token is kept
  in memory and renewed when Agora warns it expires; it is never stored.
  `INCOMING` events caused by me (my other devices) never ring. Once a call
  reached a final state, later events about it are ignored. Every call event
  carries the full participant list, so the call is rebuilt from the latest
  one. `GET /calls/active` (ringing + joinable) is asked on every reconnect,
  after roster events and when a CALL message arrives (debounced 300 ms).
- The call screens sit above the Navigator, so `CallChatLink` (wrapped around
  `HomePage`) hands the signed-in `ChatStore` to `CallOverlay` for the
  "Thêm người" picker.
- The ringtone uses the phone's default ringtone through a small method
  channel in `MainActivity.kt` (`messenger_mini/ringer`).
- The backend serializes `LocalDateTime` from a UTC clock without an offset;
  `parseDate` in `lib/core/models.dart` reads those values as UTC, like the web
  client's `parseUtc`.
- `GET /conversations/{id}/messages` returns messages without receipts, so a
  "seen" status on an older message only appears from realtime receipt events.
