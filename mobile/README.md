# Messenger Mini — Flutter (Android)

Mobile client for Messenger Mini. It uses the same Spring Boot backend as the
web frontend: REST under `/api/v1` and native WebSocket/STOMP at `/ws`.

![Chats, a chat, a group call and Settings](docs/screenshots.png)

<sub>Rendered by the screenshot tests with fake data (`flutter test screenshot_test --update-goldens`); emoji show as
boxes there because the test renderer has no emoji font.</sub>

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

- Background and foreground: coming back to the app refreshes the token if
  needed, reconnects the WebSocket at once, reloads the chat list and asks
  for calls still ringing or running (`GET /calls/active`).
- Local notifications while the app is in the background (process still
  alive): new messages (title = conversation, text = preview; tap opens the
  chat) and incoming calls (high priority, "Nghe" / "Từ chối"). Switch them
  off in Settings → Thông báo. Android 13+ asks for the permission once
  after sign-in.
- During a call a foreground service keeps the microphone (and camera) on in
  the background, with an "Đang trong cuộc gọi" notification; the screen
  stays on while video is shown.
- App identity: adaptive launcher icon (white chat bubble on `#5B5BD6`,
  themed icon on Android 13+), the same bubble on the Android 12+ splash
  screen and the in-app logo; status and navigation bars follow the light /
  dark theme.

## Layout

```text
lib/
  core/          config, models, REST client, STOMP realtime service,
                 AppLifecycle (foreground / background)
  features/
    auth/        AuthController, login / register, forgot / reset password
    chat/        ChatStore (shared chat state), chat page, message widgets and
                 cards (call / file / image), conversation info, people picker
                 (new group, add members), chat_text.dart (call wording,
                 typing label, previews, page merge)
    home/        shell with tabs: chats, people; SessionScope (what follows
                 the app in and out of the background, notification taps),
                 ForegroundSync (catch-up on resume)
    notification/ NotificationSettings (the switch), AppNotifier /
                 DeviceNotifier (flutter_local_notifications), NotificationCenter
                 (when to show what)
    file/        UploadService: POST /files then PUT to the presigned R2 URL;
                 MediaRepository: download URLs (memory cache until expiry),
                 downloads into the app folder, open in another app
    user/        edit profile page, camera / photo picker wrapper
    call/        CallController (state machine, above the Navigator), CallApi,
                 CallMedia (AgoraCallMedia), ringer + permissions, call
                 screens / overlay / minimized bar, group grid and
                 participants sheet (group_call.dart), Calls tab,
                 CallKeepAlive (in-call foreground service, screen on)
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

### Emulator and phone together (two accounts)

To chat or call between two accounts, run the app on an emulator and a phone
at the same time. `tool/run-devices.ps1` runs `adb reverse tcp:8080 tcp:8080`
on every connected device (the emulator accepts `adb reverse` too, so both
use the same URL), then `flutter run -d all
--dart-define=API_URL=http://localhost:8080`:

```powershell
.\tool\run-devices.ps1               # reverse + run on every device
.\tool\run-devices.ps1 -ReverseOnly  # only the port forwarding (e.g. after replugging)
.\tool\run-devices.ps1 -Port 8081    # backend on another port
```

Getting the phone listed by `adb devices`:

- USB debugging: Settings → About phone → Software info → tap "Build number"
  7 times, then Settings → Developer options → USB debugging. Accept the "Allow
  USB debugging?" prompt on the phone (a device shown as `unauthorized` is
  waiting for it).
- LG phones (tested on an LG V30+, Android 9) only show up in adb when the USB
  mode is **"Chỉ sạc" (charge only)**: pull down the notification shade, tap
  the USB notification and choose it.
- Wireless debugging (Android 11+ only): Developer options → Wireless
  debugging → "Pair device with pairing code", then `adb pair <ip:port>` and
  `adb connect <ip:port>`. Android 9 phones need the cable.

`flutter run` builds only for each device's CPU type (see "APK size" below), so
the phone gets a ~129 MB debug APK instead of the 274 MB one with every CPU
type.

The app supports Android 7 (API 24) and later. Below Android 13 there is no
notification permission prompt (notifications follow the system setting for
the app) and the gallery opens the system file picker instead of the photo
picker.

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
  the system settings. `VIBRATE` for ringing. Agora's `READ_PHONE_STATE` and
  `FOREGROUND_SERVICE_MEDIA_PROJECTION` (screen sharing) are removed in the
  manifest.
- `POST_NOTIFICATIONS` (Android 13+), asked once after sign-in and again when
  turning on Settings → Thông báo.
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`,
  `FOREGROUND_SERVICE_CAMERA` for the in-call service (`CallService`, type
  `microphone|camera`; each start only claims the types whose permission is
  granted).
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

## Release build

1. Create a keystore once and keep it (and its passwords) safe; every update
   of an installed app must be signed with the same key:

   ```powershell
   keytool -genkey -v -keystore android/messenger-mini-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias messenger-mini
   ```

2. Copy `android/key.properties.example` to `android/key.properties` and fill
   in the passwords. Both `key.properties` and `*.jks` are git-ignored; never
   commit them. Without `key.properties` the release build is signed with the
   debug key (Gradle prints a warning): fine for trying it, not for sharing.
3. Build against the HTTPS backend (see `docs/DEPLOY_VPS.md`):

   ```powershell
   flutter build apk --release --dart-define=API_URL=https://chat.tendomain.com
   # smaller files, one per CPU type (the Agora SDK is large):
   flutter build apk --release --split-per-abi --dart-define=API_URL=https://chat.tendomain.com
   ```

   The APKs land in `build/app/outputs/flutter-apk/`. R8 shrinks the release
   build; `android/app/proguard-rules.pro` keeps Agora's and the notification
   plugin's classes. With `--split-per-abi`, pick the APK for the phone's CPU:

   | APK | Phones |
   |---|---|
   | `app-arm64-v8a-release.apk` | almost every phone from the last ~8 years (LG V30+, ...) |
   | `app-armeabi-v7a-release.apk` | old or low-end 32-bit phones |
   | `app-x86_64-release.apk` | emulators, a few Chromebooks |

   `adb shell getprop ro.product.cpu.abi` prints a connected phone's CPU type.

If Windows refuses to run `gen_snapshot.exe` or `font-subset.exe` ("An
Application Control policy has blocked this file"), Smart App Control or a
WDAC policy is blocking the Flutter SDK's release tools; allow the Flutter
SDK folder (or build on another machine). Debug builds do not use them.

## Build notes

- `android/app/build.gradle.kts` compiles against SDK 37 (`permission_handler`
  needs it); `android/build.gradle.kts` sets `compileSdkVersion` / `minSdkVersion`
  on the root project for older plugins such as `agora_rtc_engine`.
- APK size: the Agora SDK and the debug Flutter engine are large, ×3 CPU types.
  `android/app/build.gradle.kts` leaves out Agora extensions the app never uses
  (AI noise / echo, beauty, background segmentation, face tracking, lip sync,
  spatial audio, AV1, screen sharing, ...) and the engine's Vulkan validation
  layer, and when Flutter passes `-Ptarget-platform` (`flutter run`,
  `--target-platform`) it packages only that CPU type's native libraries.
  Debug APK: 370 MB → 274 MB with every CPU type, 129 MB for one phone
  (`flutter build apk --debug --target-platform android-arm64`). For a release,
  build per ABI: `flutter build apk --release --split-per-abi`. If Agora
  features are added later (noise suppression, virtual background, ...),
  remove the matching line from the excludes.
- A debug APK rebuilt over an older one keeps the space of removed files (the
  incremental packager does not shrink it); delete
  `build/app/outputs/apk/debug/app-debug.apk` to see the real size.
- `flutter_local_notifications` needs core library desugaring
  (`isCoreLibraryDesugaringEnabled` + `desugar_jdk_libs` in
  `android/app/build.gradle.kts`).
- Launcher icon: `mipmap-anydpi-v26/ic_launcher.xml` (adaptive, background
  `@color/ic_launcher_background`, foreground and monochrome
  `@drawable/ic_launcher_foreground`); the `mipmap-*/ic_launcher.png` files are
  the round fallback for Android 7. Splash: `values-v31/styles.xml` (Android
  12+) and `drawable/launch_background.xml` (older). The bubble path is the
  same in `drawable/ic_stat_notify.xml` and `ChatBubbleMarkPainter`.

## Troubleshooting

- `Error initializing DevFS ... Lost connection to device` right after the app
  starts: the app is usually still running; only the debug connection dropped
  (common on a slow emulator). Run `flutter run` again, or `flutter attach` to
  reconnect. If it keeps happening: `adb kill-server; adb start-server`, or cold
  boot the emulator.
- Login says it cannot reach the server: check the backend is up, and on a
  phone that `adb reverse tcp:8080 tcp:8080` was run after plugging in.

## Known limits

- No push server (FCM is not part of the approved stack): notifications only
  come while the app process is alive. Once Android has stopped the app, or it
  was swiped away, messages do not notify and calls do not ring. Opening the
  app catches up (chat list, and a call still ringing shows the incoming-call
  screen).
- "Từ chối" on the call notification opens the app before declining (the
  notification plugin would otherwise run the action in a separate isolate).
- The incoming-call notification is a heads-up notification, not a
  full-screen intent, so it does not wake a locked screen by itself; the
  ringtone still plays.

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
