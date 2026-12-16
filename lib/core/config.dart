/// App-wide settings.
class AppConfig {
  AppConfig._();

  /// The FMS portal on your own PC (local environment only), started in VS
  /// Code (FMS-main, Ctrl+Shift+B) on port 8001.
  ///
  /// 127.0.0.1 works in Chrome on the PC, and on a USB-connected phone because
  /// "Run on phone.bat" runs `adb reverse tcp:8001 tcp:8001`. For a phone on
  /// Wi-Fi instead, enter http://<your PC's IP>:8001 under Server.
  static const String defaultBaseUrl = 'http://127.0.0.1:8001';

  static const String appName = 'FMS Attendance';

  /// The account the "Fill test login" button on the sign-in screen puts in.
  /// The button only shows in debug builds (flutter run), never in a release
  /// APK, so these never travel to other phones.
  static const String testEmail = 'test@admin.com';
  static const String testPassword = 'Iunc@123';

  /// The fixed Station Master account (attendance only), for the
  /// "Fill station master" button. Debug builds only, like the one above.
  static const String stationMasterEmail = 'stationmaster@fms.com';
  static const String stationMasterPassword = 'Station@123';

  /// Records fetched per page on the attendance lists.
  static const int pageSize = 30;
}
