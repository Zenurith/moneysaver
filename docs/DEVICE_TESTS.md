# Tests on a device

`flutter test` on the computer runs every test and is the check for every change. Three files also run on Android, and none of them uses a server:

| File in `integration_test/` | What it adds |
|---|---|
| `scan_test.dart` | The whole app with the real ML Kit and made-up pictures |
| `phone_test.dart` | The real secure storage, and scheduling reminders |
| `screens_test.dart` | Every test of `test/views/` on a device. Takes 20 minutes, so only before a release |

- **They erase the data of the app on the device**, including transactions that wait to be sent, because Flutter may uninstall it. Use an emulator: `flutter test integration_test/scan_test.dart -d emulator-5554`.
- For a phone with the real app on it, run them from a copy of the project with another `applicationId` in `android/app/build.gradle.kts`. Keep the phone unlocked: behind the lock screen nothing is drawn, and the tests wait forever.
- `openTestApp()` replaces what differs between devices: the screen, its bars, the keyboard, the clock format and how far a finger moves before it drags.
- Not covered: the real server and the AI functions, the camera and gallery, showing a notification, and the app really going to the background.
