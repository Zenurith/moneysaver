import 'package:material_ui/material_ui.dart';

import 'app_icons.dart';

const appName = 'Money Saver';

/// Lime, only for filled areas under [onLime]. Too faint for text, icons or
/// lines on a light surface.
const lime = Color(0xFF87EA5C);
const onLime = Color(0xFF083400);

/// Used only where the app celebrates.
const papaya = Color(0xFFFFBD89), cottonCandy = Color(0xFFFFD5F0);

/// Fields are as round as a pill at their usual height.
const fieldRadius = 28.0, cardRadius = 32.0;

/// Colours that differ between light and dark. Read them with
/// `context.colors`.
class AppColors extends ThemeExtension<AppColors> {
  /// Text and icons.
  final Color ink;
  final Color mutedInk;
  final Color canvas;

  /// Fields, sheets, dialogs and bars.
  final Color surface;

  /// Cards and other quiet surfaces on the canvas.
  final Color cardFill;
  final Color outline;

  /// Outline of fields and buttons, darker than the lines between rows.
  final Color controlOutline;

  /// Bars that are not the one to look at first.
  final Color quietBar;

  /// Always with an icon, a sign or words, like [negative] and [warning].
  final Color positive;
  final Color negative;
  final Color onNegative;
  final Color warning;
  final Color focus;

  /// Spending in charts, next to [positive] for income.
  final Color spending;

  /// The surface of the month's result and sign-in, and what is on it.
  final Color cover;
  final Color onCover;
  final Color onCoverMuted;
  final Color coverLine;

  /// Cards with a colour of their own, and what is on them.
  final Color billsFill;
  final Color onBills;
  final Color savingsFill;
  final Color onSavings;

  const AppColors({
    required this.ink,
    required this.mutedInk,
    required this.canvas,
    required this.surface,
    required this.cardFill,
    required this.outline,
    required this.controlOutline,
    required this.quietBar,
    required this.positive,
    required this.negative,
    required this.onNegative,
    required this.warning,
    required this.focus,
    required this.spending,
    required this.cover,
    required this.onCover,
    required this.onCoverMuted,
    required this.coverLine,
    required this.billsFill,
    required this.onBills,
    required this.savingsFill,
    required this.onSavings,
  });

  static const light = AppColors(
    ink: Color(0xFF083400),
    mutedInk: Color(0xFF58717A),
    canvas: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    cardFill: Color(0xFFF2F6EF),
    outline: Color(0xFFDCE4D8),
    controlOutline: Color(0xFF58717A),
    quietBar: Color(0xFFA3B39C),
    positive: Color(0xFF008026),
    negative: Color(0xFFCF2929),
    onNegative: Color(0xFFFFFFFF),
    warning: Color(0xFF9A6500),
    focus: Color(0xFF0097C7),
    spending: Color(0xFF2A0831),
    cover: Color(0xFF87EA5C),
    onCover: Color(0xFF083400),
    onCoverMuted: Color(0xFF1F4A17),
    coverLine: Color(0x33083400),
    billsFill: Color(0xFFFFBD89),
    onBills: Color(0xFF083400),
    savingsFill: Color(0xFFFFD5F0),
    onSavings: Color(0xFF083400),
  );

  static const dark = AppColors(
    ink: Color(0xFFF1F7EC),
    mutedInk: Color(0xFFA3B5A0),
    canvas: Color(0xFF0D150A),
    surface: Color(0xFF141E10),
    cardFill: Color(0xFF1A2616),
    outline: Color(0xFF2C3B27),
    controlOutline: Color(0xFF7F9480),
    quietBar: Color(0xFF56694F),
    positive: Color(0xFF87EA5C),
    negative: Color(0xFFFF8A80),
    onNegative: Color(0xFF370305),
    warning: Color(0xFFFFC04D),
    focus: Color(0xFF4CC3EC),
    spending: Color(0xFF9C54B3),
    cover: Color(0xFF0E4A04),
    onCover: Color(0xFF87EA5C),
    onCoverMuted: Color(0xFFC4E8B4),
    coverLine: Color(0x3387EA5C),
    billsFill: Color(0xFF4A0A0D),
    onBills: Color(0xFFFFBD89),
    savingsFill: Color(0xFF3B1145),
    onSavings: Color(0xFFFFD5F0),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension AppColorsOfContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Huge, tightly stacked text for the name on sign-in and a reached goal.
TextStyle displayStyle(Color color) => TextStyle(
  fontSize: 96,
  height: .8,
  fontWeight: FontWeight.w900,
  letterSpacing: -2,
  color: color,
);

ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  // Sizes are larger than usual, because the small letters of this font are low.
  TextStyle text(
    double size,
    double height, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double spacing = 0,
  }) => TextStyle(
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    color: color ?? c.ink,
    letterSpacing: spacing,
  );
  const strong = FontWeight.w600;
  final styles = TextTheme(
    headlineLarge: text(50, 52, weight: strong, spacing: -.5),
    headlineMedium: text(36, 40, weight: strong, spacing: -.3),
    headlineSmall: text(28, 32, weight: strong, spacing: -.18),
    titleLarge: text(25, 28, weight: strong, spacing: -.12),
    titleMedium: text(18, 24, weight: strong),
    titleSmall: text(16, 20, weight: strong),
    bodyLarge: text(18, 24),
    bodyMedium: text(16, 20),
    bodySmall: text(14, 16, color: c.mutedInk),
    labelLarge: text(16, 20, weight: strong),
    labelMedium: text(14, 16, weight: strong),
    labelSmall: text(14, 16),
  );
  const pill = StadiumBorder();
  const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 14);
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(fieldRadius),
    borderSide: BorderSide(color: c.controlOutline),
  );
  final base = ThemeData(
    fontFamily: 'League Spartan',
    scaffoldBackgroundColor: c.canvas,
    canvasColor: c.canvas,
    colorScheme: ColorScheme.fromSeed(seedColor: lime, brightness: brightness)
        .copyWith(
          primary: c.ink,
          onPrimary: c.canvas,
          error: c.negative,
          onError: c.onNegative,
          onSurface: c.ink,
          onSurfaceVariant: c.mutedInk,
          secondaryContainer: lime,
          onSecondaryContainer: onLime,
          surface: c.surface,
          surfaceContainerLowest: c.surface,
          surfaceContainerLow: c.surface,
          surfaceContainer: c.surface,
          surfaceContainerHigh: c.surface,
          surfaceContainerHighest: c.outline,
          surfaceTint: Colors.transparent,
        ),
    textTheme: styles,
    extensions: [c],
  );
  // Unlike `styles`, these include the font.
  final textTheme = base.textTheme;
  return base.copyWith(
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(AppIcons.arrowLeft),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.canvas,
      foregroundColor: c.ink,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: c.focus, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      labelStyle: TextStyle(color: c.mutedInk),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lime,
        foregroundColor: onLime,
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: pill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        side: BorderSide(color: c.controlOutline),
        shape: pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: pill),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const Icon(AppIcons.check),
      style: SegmentedButton.styleFrom(
        foregroundColor: c.mutedInk,
        selectedForegroundColor: onLime,
        selectedBackgroundColor: lime,
        side: BorderSide(color: c.controlOutline),
        shape: pill,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: lime,
      foregroundColor: onLime,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: pill,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: c.surface,
      indicatorColor: lime,
      // Small enough for "Transactions" to fit on one line at 360 wide.
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => textTheme.labelMedium?.copyWith(
          fontSize: 13,
          letterSpacing: -.1,
          color: states.contains(WidgetState.selected) ? c.ink : c.mutedInk,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: textTheme.bodyLarge?.copyWith(fontSize: 17),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        fontSize: 15,
        color: c.mutedInk,
      ),
      iconColor: c.mutedInk,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      dragHandleColor: c.controlOutline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(cardRadius)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: c.cardFill,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.outline, thickness: 1, space: 1),
  );
}
