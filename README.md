# FMS Attendance (Flutter app)

A phone app for two modules of the FMS portal: **Driver Attendance** and
**Vehicle Attendance**. It signs in with the same email and password as the
portal and reads and writes the portal's own database through the portal's new
mobile API (`/api/v1/...`), so whatever is marked on the phone shows on the
portal straight away, and the other way round.

## What is in it

Each module mirrors the portal's screens:

| Portal screen | In the app |
|---|---|
| Attendance list (From / To filter, totals) | First tab, with search and endless scrolling |
| Add Attendance (date, filters, bulk actions, Select All, pool driver / pool vehicle) | "Add Attendance" button |
| View Details, Edit, Delete | Tap a record |
| Monthly Attendance list and one driver's / vehicle's month with the status filter | Second tab |

The app applies the portal's rules (and the server checks them again): no
future dates, one record per driver or vehicle per day, Leave not offered for
vehicles, a pool vehicle only with Under maintanance / Inspection and only once
per save. Drivers or vehicles that already have attendance on the chosen date
are shown as "Already marked" instead of failing when you save.

Not in the app (yet): the Excel exports.

## Set up Flutter in VS Code (no Android Studio)

The quickest way to run the app needs only VS Code, the Flutter SDK and
Chrome: the app runs in a Chrome window on your PC.

1. **Flutter extension.** In VS Code: Extensions (Ctrl+Shift+X) → search
   **Flutter** → Install (publisher: Dart Code). It also installs Dart.
2. **Flutter SDK.** Ctrl+Shift+P → **Flutter: New Project**. VS Code says it
   can't find a Flutter SDK → click **Download SDK** → pick a folder without
   spaces, e.g. `C:\Users\ashhe\develop` → wait for it to finish (a few
   minutes) → click **Add SDK to PATH**. Then close the "New Project" prompt
   (press Esc), and **restart VS Code**.
3. **Check.** Open a new VS Code terminal (Ctrl+`) and run `flutter doctor`.
   For Chrome you need ✓ on **Flutter** and **Chrome**. Ignore the
   Android toolchain and Visual Studio lines for now.

## Run the app in Chrome

1. The local portal must be running: `D:\FMS APP\run_portal_locally\Start FMS portal`
   (http://127.0.0.1:8001).
2. In VS Code: File → Open Folder → `D:\FMS APP\FMS-app-app-`.
3. First time only, in the VS Code terminal:

   ```
   .\setup_windows.bat
   ```

   (`flutter create .` only adds the Android/web project files that are not
   here yet; it does not touch the app's code.)
4. Bottom-right of VS Code, click the device name and choose **Chrome**.
5. Press **F5** (Run → Start Debugging). Chrome opens with the app.
6. Tap **Fill test login** → **Sign in** (test@admin.com).

From the terminal the same is `flutter run -d chrome`.

## Later: on an Android phone (still no Android Studio)

Building for a phone needs the Android SDK, but not Android Studio:
install a JDK 17 and Google's "command line tools only" package, then
`flutter config --android-sdk <folder>`, `sdkmanager "platform-tools"
"platforms;android-35" "build-tools;35.0.0"` and `flutter doctor
--android-licenses`. Then connect the phone by USB (USB debugging on) and
pick it as the device, or run `flutter build apk --release` and copy
`build\app\outputs\flutter-apk\app-release.apk` to the phone. Ask for a
step-by-step when you get there.

Sign in with a portal account whose role has the **driver attendances** and/or
**vehicle attendances** permission (portal → Roles). The local database is a
copy of the live one, so the same emails and passwords work.

## Server address (local only)

The app talks only to the FMS portal running on your own PC
(`D:\FMS APP\run_portal_locally\Start FMS portal`, or the VS Code task).
The address is set under **Server** on the sign-in screen:

| Where the app runs | Server address | Start the portal with |
|---|---|---|
| Chrome on this PC | `http://127.0.0.1:8001` (the default in Chrome) | "Start FMS portal" or VS Code task "Start portal" |
| Android emulator on the same PC | `http://10.0.2.2:8001` (the default on Android) | "Start FMS portal" or VS Code task "Start portal" |
| Real phone on the same Wi-Fi | `http://<your PC's IP>:8001` (find it with `ipconfig`, "IPv4 Address") | VS Code task "Start portal for phones on this Wi-Fi", and allow PHP in the Windows firewall prompt |

The default is in `lib/core/config.dart`.

## Code layout

```
lib/
  main.dart                     app start, sign-in / home switch
  core/config.dart              default server address
  core/api_client.dart          HTTP + error handling
  core/fms_api.dart             every API call the app makes
  core/session.dart             sign-in, token storage, permissions
  models/models.dart            data read from the API
  ui/widgets.dart               shared widgets (status chips, pickers, ...)
  screens/login_screen.dart
  screens/home_screen.dart
  screens/driver/...            Driver Attendance screens
  screens/vehicle/...           Vehicle Attendance screens
  screens/shared/monthly_screens.dart   Monthly Attendance (both modules)
```

To add another portal module later: add its endpoints in the portal's
`routes/api.php`, its calls in `core/fms_api.dart`, its data in
`models/models.dart`, and a card for it on `screens/home_screen.dart`.
