import 'package:material_ui/material_ui.dart';

const appName = 'Money Saver';

const ink = Color(0xFF1C2622);
const mutedInk = Color(0xFF59645E);
const green = Color(0xFF34785B);
const canvas = Color(0xFFF9FAF8);
const outline = Color(0xFFE5E8E4);
const warning = Color(0xFFB26A00);
const selectedFill = Color(0xFFE9EFEB);

/// Outline of fields and buttons, darker than the lines between rows.
const controlOutline = Color(0xFFC9D0CB);

/// Bars that are not the one to look at first.
const quietBar = Color(0xFFA3B0A8);

/// The deep green passbook cover, and what is written on it.
const cover = Color(0xFF1D4636);
const onCover = Color(0xFFF4F7F3);
const onCoverMuted = Color(0xFFB9CDC1);
const coverLine = Color(0x24F4F7F3);

const controlRadius = 10.0, cardRadius = 16.0;

ThemeData buildAppTheme() {
  // Digits share one width, so amounts line up in columns.
  TextStyle text(
    double size,
    double height, {
    FontWeight weight = FontWeight.w400,
    Color color = ink,
    double spacing = 0,
  }) => TextStyle(
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  const medium = FontWeight.w500;
  final styles = TextTheme(
    headlineLarge: text(36, 44, weight: medium, spacing: -.5),
    headlineMedium: text(28, 36, weight: medium),
    headlineSmall: text(22, 28, weight: medium),
    titleLarge: text(18, 24, weight: medium),
    titleMedium: text(16, 24, weight: medium),
    titleSmall: text(14, 20, weight: medium),
    bodyLarge: text(16, 24),
    bodyMedium: text(14, 20),
    bodySmall: text(12, 16, color: mutedInk),
    labelLarge: text(14, 20, weight: medium),
    labelMedium: text(12, 16, weight: medium),
    labelSmall: text(12, 16),
  );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(controlRadius),
  );
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(controlRadius),
    borderSide: const BorderSide(color: controlOutline),
  );
  final base = ThemeData(
    scaffoldBackgroundColor: canvas,
    canvasColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: green).copyWith(
      primary: green,
      onSurface: ink,
      onSurfaceVariant: mutedInk,
      secondaryContainer: selectedFill,
      onSecondaryContainer: ink,
      surface: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Colors.white,
      surfaceContainerHighest: selectedFill,
      surfaceTint: Colors.transparent,
    ),
    textTheme: styles,
  );
  // Unlike `styles`, these include the font of the platform.
  final textTheme = base.textTheme;
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      contentPadding: const EdgeInsets.all(16),
      labelStyle: const TextStyle(color: mutedInk),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        side: const BorderSide(color: controlOutline),
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: controlShape),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: mutedInk,
        selectedForegroundColor: ink,
        selectedBackgroundColor: selectedFill,
        side: const BorderSide(color: controlOutline),
        shape: controlShape,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: green,
      foregroundColor: Colors.white,
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
      highlightElevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: Colors.white,
      indicatorColor: selectedFill,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: textTheme.bodyLarge?.copyWith(fontSize: 15),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        fontSize: 13,
        color: mutedInk,
      ),
      iconColor: mutedInk,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      dragHandleColor: controlOutline,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: const BorderSide(color: outline),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: outline,
      thickness: 1,
      space: 1,
    ),
  );
}
