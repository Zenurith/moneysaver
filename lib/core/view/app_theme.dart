import 'package:material_ui/material_ui.dart';

const appName = 'Money Saver';

/// Page background, and the surfaces that step up from it. Depth comes from
/// these steps, never from shadows.
const canvas = Color(0xFF0F1011);
const abyss = Color(0xFF090A0B);
const graphite = Color(0xFF2E2E2E);
const steel = Color(0xFF3F4041);

const textPrimary = Color(0xFFF5F5F7);
const textMuted = Color(0xFFA9A9AB);
const outline = Color(0x1AFFFFFF);

/// Outline of fields and buttons, brighter than the lines between rows.
const controlOutline = Color(0x4DFFFFFF);

/// Colour panels for the few things to look at first. Text on them is always
/// [onTile], because white is hard to read on the lighter ones.
const iris = Color(0xFF847DFF);
const orchid = Color(0xFFDD90D8);
const periwinkle = Color(0xFF90B8F0);
const onTile = canvas;
const tileLine = Color(0x400F1011);

/// Data only: bars, chart marks and status icons. Never text.
const signal = Color(0xFF00A5CC);
const quietBar = Color(0xFF7D7E7F);
const warning = Color(0xFFF0B35A);
const danger = Color(0xFFFF8F85);

const controlRadius = 8.0, cardRadius = 16.0, tileRadius = 24.0;

const displayFont = 'Newsreader', _interfaceFont = 'Inter';

/// Amounts in lists. Every digit has the same width, so they line up.
const dataText = TextStyle(
  fontFamily: 'RobotoMono',
  fontSize: 14,
  letterSpacing: 0,
);

ThemeData buildAppTheme() {
  TextStyle display(double size, double height) => TextStyle(
    fontFamily: displayFont,
    fontSize: size,
    height: height / size,
    fontWeight: FontWeight.w300,
    color: textPrimary,
    letterSpacing: 0,
    fontFeatures: const [FontFeature.liningFigures()],
  );
  TextStyle text(double size, double height, {Color color = textPrimary}) =>
      TextStyle(
        fontSize: size,
        height: height / size,
        fontWeight: FontWeight.w400,
        color: color,
        letterSpacing: 0,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
  final styles = TextTheme(
    displaySmall: display(56, 56),
    headlineLarge: display(48, 48),
    headlineMedium: display(38, 40),
    headlineSmall: display(24, 28),
    titleLarge: display(24, 28),
    titleMedium: text(16, 24),
    titleSmall: text(14, 20),
    bodyLarge: text(16, 24),
    bodyMedium: text(14, 20),
    bodySmall: text(12, 16, color: textMuted),
    labelLarge: text(15, 20),
    labelMedium: text(12, 16),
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
    canvasColor: graphite,
    fontFamily: _interfaceFont,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: iris,
          brightness: Brightness.dark,
        ).copyWith(
          primary: Colors.white,
          onPrimary: Colors.black,
          primaryContainer: steel,
          onPrimaryContainer: textPrimary,
          secondaryContainer: steel,
          onSecondaryContainer: textPrimary,
          tertiaryContainer: steel,
          onTertiaryContainer: textPrimary,
          onSurface: textPrimary,
          onSurfaceVariant: textMuted,
          surface: graphite,
          surfaceContainerLowest: abyss,
          surfaceContainerLow: graphite,
          surfaceContainer: graphite,
          surfaceContainerHigh: graphite,
          surfaceContainerHighest: steel,
          surfaceTint: Colors.transparent,
          inverseSurface: const Color(0xFFCACACA),
          onInverseSurface: Colors.black,
          error: danger,
          onError: Colors.black,
          outline: controlOutline,
          outlineVariant: outline,
        ),
    textTheme: styles,
  );
  // Unlike `styles`, these include the font of the platform.
  final textTheme = base.textTheme;
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: textPrimary,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.black,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      contentPadding: const EdgeInsets.all(16),
      labelStyle: const TextStyle(color: textMuted),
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
        foregroundColor: textPrimary,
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
        foregroundColor: textMuted,
        selectedForegroundColor: textPrimary,
        selectedBackgroundColor: steel,
        side: const BorderSide(color: outline),
        shape: controlShape,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: controlShape,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: abyss,
      indicatorColor: steel,
      // Small enough for "Transactions" to fit on one line on narrow phones.
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => textTheme.labelMedium?.copyWith(
          fontSize: 11,
          color: states.contains(WidgetState.selected)
              ? textPrimary
              : textMuted,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: textTheme.bodyLarge?.copyWith(fontSize: 15),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        fontSize: 13,
        color: textMuted,
      ),
      iconColor: textMuted,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: graphite,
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
      color: graphite,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: outline,
      thickness: 1,
      space: 1,
    ),
  );
}
