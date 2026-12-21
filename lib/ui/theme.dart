import 'package:flutter/material.dart';

/// Formula One / FMS brand colours (design "Sample C: bold red header").
class Brand {
  Brand._();

  static const Color red = Color(0xFFC62828);
  static const Color redDark = Color(0xFF9B1C1C);
  static const Color redSoft = Color(0xFFFDECEC);
  static const Color onRedMuted = Color(0xFFFFE4E4);
  static const Color ink = Color(0xFF101828);
  static const Color muted = Color(0xFF475467);
  static const Color line = Color(0xFFE4E7EC);
  static const Color background = Color(0xFFF6F7F9);
  static const Color blueSoft = Color(0xFFEAF2FF);
  static const Color blue = Color(0xFF1D4ED8);
  static const Color amberSoft = Color(0xFFFEF3E2);
  static const Color amber = Color(0xFFB54708);

  static const String logoAsset = 'assets/images/formula_one_logo.png';
}

/// The app-wide look: red rounded headers, white rounded cards, pill buttons.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.red,
    primary: Brand.red,
    onPrimary: Colors.white,
    surface: Colors.white,
  );
  const radius = BorderRadius.all(Radius.circular(14));
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: color, width: width));

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: Brand.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: Brand.red,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Brand.red,
      unselectedLabelColor: Colors.white,
      labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      indicator: ShapeDecoration(color: Colors.white, shape: StadiumBorder()),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: Color(0x33101828),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.red,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.ink,
        backgroundColor: Colors.white,
        minimumSize: const Size(64, 46),
        shape: const StadiumBorder(),
        side: const BorderSide(color: Color(0xFFD0D5DD)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Brand.red, shape: const StadiumBorder()),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Brand.red,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: StadiumBorder(),
      extendedTextStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border(const Color(0xFFD0D5DD)),
      enabledBorder: border(const Color(0xFFD0D5DD)),
      focusedBorder: border(Brand.red, 1.6),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.6),
      disabledBorder: border(Brand.line),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFFD0D5DD))),
      backgroundColor: Colors.white,
      selectedColor: Brand.redSoft,
      labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Brand.ink),
      showCheckmark: false,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    snackBarTheme: const SnackBarThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Brand.red),
    listTileTheme: const ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
  );
}
