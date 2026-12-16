# Kindernest — Flutter app (Admin · Teacher · Parent)

Backend: `https://playboyschool.onrender.com/api/v1` (override with `--dart-define=API_URL=...`).

## Run
Production API:
```
flutter run
```
Android emulator against a local backend:
```
flutter run --dart-define=API_URL=http://10.0.2.2:3000/api/v1
```
Chrome (no Android/Xcode needed):
```
flutter run -d chrome
```

Requires Android Studio (Android SDK) and/or Xcode — not yet installed on this machine.

## Structure
Mirrors the web app's phone view (same tokens as `frontend/src/app/globals.css`, light + dark, Xorbay logo in `assets/logo.png`).
- `lib/core` — config, Dio API client (bearer + refresh-on-401), session (secure storage), offline queue, theme tokens
- `lib/widgets/shell.dart` — mobile NotebookShell: header, search pill, Rooms / Quick Actions drawers, rounded canvas
- `lib/features/family` — Parent: Daily Feed, Photos & Videos, Fees, Messages, Parent Notes, Pickups, Menu & Plan
- `lib/features/teacher` — Teacher/Staff: Home, Classes, roster (check-in/out/absent via `/teacher/sync`), Photos, Parent Chats, activity + incident composers

Only Teacher/Staff and Parent accounts can sign in. Admin, super-admin and student are rejected.

## Not done yet
In-app payments (Razorpay/Cashfree SDKs), push notifications (FCM), realtime `/stream`, video upload, Google Sans font.
