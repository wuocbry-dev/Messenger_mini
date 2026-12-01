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
- Profile: view details, change display name.

Not yet: sending images/files (R2), voice calls (Agora), creating groups.
Image, file and call messages from the web show as a short placeholder.

## Layout

```text
lib/
  core/        config, models, REST client, STOMP realtime service
  features/
    auth/      AuthController, login and register pages
    chat/      ChatStore (shared chat state), chat page
    home/      tabs: chats, people, profile
  shared/      avatar, formatting and small widgets
```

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

## Checks

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

## Troubleshooting

- `Error initializing DevFS ... Lost connection to device` right after the app
  starts: the app is usually still running; only the debug connection dropped
  (common on a slow emulator). Run `flutter run` again, or `flutter attach` to
  reconnect. If it keeps happening: `adb kill-server; adb start-server`, or cold
  boot the emulator.
- Login says it cannot reach the server: check the backend is up, and on a
  phone that `adb reverse tcp:8080 tcp:8080` was run after plugging in.

## Notes

- The backend serializes `LocalDateTime` from a UTC clock without an offset;
  `parseDate` in `lib/core/models.dart` reads those values as UTC, like the web
  client's `parseUtc`.
- `GET /conversations/{id}/messages` returns messages without receipts, so a
  "seen" status on an older message only appears from realtime receipt events.
