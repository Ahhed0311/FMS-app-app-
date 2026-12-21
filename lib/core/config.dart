/// App-wide settings.
class AppConfig {
  AppConfig._();

  /// The FMS portal on your own PC (local environment only), reached over
  /// Wi-Fi. Started by "Start portal for phones (Wi-Fi).bat" in
  /// D:\FMS APP\run_portal_locally, which serves FMS-APP on port 8002 and
  /// shows this PC's address. If the PC's Wi-Fi address changes, type the
  /// new one under Server on the sign-in screen; the app remembers it.
  static const String defaultBaseUrl = 'http://192.168.18.79:8002';

  /// The old USB-only address. A phone that saved it earlier is moved to
  /// [defaultBaseUrl] automatically (see Session.restore).
  static const String oldUsbBaseUrl = 'http://127.0.0.1:8001';

  static const String appName = 'FMS Attendance';

  /// Shows the "Fill test login" and "Fill station master" buttons on the
  /// sign-in screen, in debug builds and in the release APK. Anyone with the
  /// APK can then sign in with these accounts: set this to false before
  /// giving the APK to people who should not have them.
  static const bool showTestLoginButtons = true;

  /// The account the "Fill test login" button on the sign-in screen puts in.
  static const String testEmail = 'test@admin.com';
  static const String testPassword = 'Iunc@123';

  /// The fixed Station Master account (attendance only), for the
  /// "Fill station master" button.
  static const String stationMasterEmail = 'stationmaster@fms.com';
  static const String stationMasterPassword = 'Station@123';

  /// Records fetched per page on the attendance lists.
  static const int pageSize = 30;
}
