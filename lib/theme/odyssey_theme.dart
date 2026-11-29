import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// One full set of colours. Odyssey has a light and a dark one.
@immutable
class Palette {
  const Palette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surface2,
    required this.foreground,
    required this.body,
    required this.muted,
    required this.border,
    required this.input,
    required this.inkCard,
    required this.onInkCard,
    required this.inkMuted,
    required this.accent,
    required this.accentStrong,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;

  /// A lime-tinted surface for highlights and selected rows.
  final Color surface2;
  final Color foreground;

  /// Long text: a touch softer than [foreground], still well above 4.5:1.
  final Color body;
  final Color muted;

  /// Decorative only — never the only edge of a control.
  final Color border;

  /// Input borders: 3:1 against the surface.
  final Color input;

  /// The near-black hero card, dark in both themes.
  final Color inkCard;
  final Color onInkCard;
  final Color inkMuted;

  /// Electric lime. Primary action, active state, one highlighted series.
  /// Never text on a light background.
  final Color accent;
  final Color accentStrong;

  /// Text and icons on lime: always ink.
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color danger;
}

const lightPalette = Palette(
  brightness: Brightness.light,
  background: Color(0xFFF2F7EC),
  surface: Color(0xFFFFFFFF),
  surface2: Color(0xFFE6F2D8),
  foreground: Color(0xFF0E0F0C),
  body: Color(0xFF262922),
  muted: Color(0xFF5B6157),
  border: Color(0xFFDDE5D3),
  input: Color(0xFF7C8376),
  inkCard: Color(0xFF16180F),
  onInkCard: Color(0xFFF2F7EC),
  inkMuted: Color(0xFFA3AA9C),
  accent: Color(0xFFC6F432),
  accentStrong: Color(0xFFA6D514),
  onAccent: Color(0xFF0E0F0C),
  success: Color(0xFF15803D),
  warning: Color(0xFFB45309),
  danger: Color(0xFFB91C1C),
);

const darkPalette = Palette(
  brightness: Brightness.dark,
  background: Color(0xFF0B0C0A),
  surface: Color(0xFF151712),
  surface2: Color(0xFF1E2119),
  foreground: Color(0xFFF2F7EC),
  body: Color(0xFFDCE1D5),
  muted: Color(0xFFA3AA9C),
  border: Color(0xFF2A2E25),
  input: Color(0xFF7F8679),
  inkCard: Color(0xFF22261B),
  onInkCard: Color(0xFFF2F7EC),
  inkMuted: Color(0xFFA3AA9C),
  accent: Color(0xFFC6F432),
  accentStrong: Color(0xFFA6D514),
  onAccent: Color(0xFF0E0F0C),
  success: Color(0xFF4ADE80),
  warning: Color(0xFFFBBF24),
  danger: Color(0xFFF87171),
);

/// The colours in use. Read these, never raw hex, in widgets. Older names
/// (canvas, card, ink…) map onto the Lime & Ink tokens.
abstract final class AppColors {
  static Palette _p = lightPalette;

  static Palette get palette => _p;
  static bool get isDark => _p.brightness == Brightness.dark;
  static void use(Palette p) => _p = p;

  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surface2 => _p.surface2;
  static Color get foreground => _p.foreground;
  static Color get border => _p.border;
  static Color get input => _p.input;
  static Color get inkCard => _p.inkCard;
  static Color get onInkCard => _p.onInkCard;
  static Color get inkMuted => _p.inkMuted;
  static Color get accent => _p.accent;
  static Color get accentStrong => _p.accentStrong;
  static Color get onAccent => _p.onAccent;
  static Color get success => _p.success;
  static Color get warning => _p.warning;
  static Color get danger => _p.danger;

  // Long-standing names, kept so every screen speaks the same tokens.
  static Color get canvas => _p.background;
  static Color get card => _p.surface;
  static Color get tile => _p.surface2;
  static Color get line => _p.border;
  static Color get ink => _p.foreground;
  static Color get body => _p.body;
  static Color get muted => _p.muted;
  static Color get sage => _p.surface2;
  static Color get sageInk => _p.foreground;
  static Color get alert => _p.danger;
}

/// Corner radii: inputs, cards, hero cards. Buttons, chips, the dock and
/// avatars are fully round.
abstract final class AppRadius {
  static const input = 12.0;
  static const card = 24.0;
  static const hero = 32.0;
}

/// The 4/8 grid.
abstract final class AppSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const screen = 20.0;
  static const section = 32.0;
}

/// Shadows: e1 for cards, e2 for the dock and sheets.
abstract final class AppShadow {
  static List<BoxShadow> get e1 => [
    BoxShadow(
      color: const Color(0xFF0E0F0C)
          .withValues(alpha: AppColors.isDark ? 0.3 : 0.04),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
    BoxShadow(
      color: const Color(0xFF0E0F0C)
          .withValues(alpha: AppColors.isDark ? 0.35 : 0.06),
      blurRadius: 20,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> get e2 => [
    BoxShadow(
      color: const Color(0xFF0E0F0C)
          .withValues(alpha: AppColors.isDark ? 0.6 : 0.18),
      blurRadius: 40,
      offset: const Offset(0, 12),
    ),
  ];
}

/// Motion tokens: physical, springy, short.
abstract final class AppMotion {
  static const press = SpringDescription(mass: 1, stiffness: 600, damping: 32);
  static const ui = SpringDescription(mass: 1, stiffness: 320, damping: 30);
  static const soft = SpringDescription(mass: 1, stiffness: 140, damping: 20);

  static const micro = Duration(milliseconds: 120);
  static const enter = Duration(milliseconds: 260);
  static const exit = Duration(milliseconds: 180);
  static const ease = Cubic(0.16, 1, 0.3, 1);
  static const staggerList = Duration(milliseconds: 40);
  static const staggerHero = Duration(milliseconds: 60);

  /// True when the phone asks for less motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// The type scale. Every size snaps to one of these steps.
const _scale = [12.0, 13.0, 15.0, 17.0, 20.0, 24.0, 32.0, 44.0, 64.0, 96.0];

double _snap(double size) {
  var best = _scale.first;
  for (final s in _scale) {
    if ((s - size).abs() < (best - size).abs()) best = s;
  }
  return best;
}

const _tabular = [FontFeature.tabularFigures()];

/// Bricolage Grotesque for display, Geist for everything else. Numbers are
/// always tabular, so figures line up and don't jump as they change.
abstract final class OdysseyType {
  /// Headlines and big numbers. Long text set through here (a tall
  /// [height]) falls back to the UI face, which reads better in paragraphs.
  static TextStyle display(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w600,
    bool italic = false,
    double? height,
    double letterSpacing = 0,
  }) {
    final s = _snap(size);
    final reading = italic || (height != null && height >= 1.4);
    if (reading) {
      return GoogleFonts.geist(
        fontSize: s,
        color: color ?? AppColors.foreground,
        fontWeight: weight.value > 500 ? FontWeight.w500 : FontWeight.w400,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        height: height,
        fontFeatures: _tabular,
      );
    }
    return GoogleFonts.bricolageGrotesque(
      fontSize: s,
      color: color ?? AppColors.foreground,
      fontWeight: weight.value < 600 ? FontWeight.w600 : weight,
      height: height ?? 1.1,
      letterSpacing: s * -0.02,
      fontFeatures: _tabular,
    );
  }

  /// Body and UI text. Never below 12.
  static TextStyle sans(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
    double letterSpacing = 0,
    double? height,
  }) => GoogleFonts.geist(
    fontSize: _snap(size < 12 ? 12 : size),
    color: color ?? AppColors.foreground,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    height: height,
    fontFeatures: _tabular,
  );

  /// Small labels. Sentence case reads better than capitals, so this is
  /// the UI face at a small step, a little heavier.
  static TextStyle caps(
    double size, {
    Color? color,
    double letterSpacing = 0.2,
    FontWeight weight = FontWeight.w600,
  }) => GoogleFonts.geist(
    fontSize: _snap(size < 12 ? 12 : size),
    color: color ?? AppColors.muted,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    fontFeatures: _tabular,
  );

  /// Starts every face downloading so text is ready when it first shows.
  static Future<void> warmUp() {
    display(24);
    display(24, weight: FontWeight.w700);
    sans(15);
    sans(15, weight: FontWeight.w500);
    sans(15, weight: FontWeight.w600);
    sans(15, weight: FontWeight.w700);
    display(17, italic: true);
    return GoogleFonts.pendingFonts();
  }
}

ThemeData buildOdysseyTheme() {
  final p = AppColors.palette;
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.inkCard,
    onSecondary: p.onInkCard,
    error: p.danger,
    onError: p.surface,
    surface: p.background,
    onSurface: p.foreground,
    surfaceContainerHighest: p.surface2,
    outline: p.input,
    outlineVariant: p.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    splashFactory: InkSparkle.splashFactory,
    textTheme: TextTheme(
      headlineMedium: OdysseyType.display(24),
      titleLarge: OdysseyType.sans(20, weight: FontWeight.w600),
      titleMedium: OdysseyType.sans(17, weight: FontWeight.w600),
      bodyLarge: OdysseyType.sans(17, color: p.body),
      bodyMedium: OdysseyType.sans(15, color: p.body),
      labelLarge: OdysseyType.sans(15, weight: FontWeight.w600),
      labelSmall: OdysseyType.sans(12, color: p.muted),
    ),
    iconTheme: IconThemeData(color: p.foreground, size: 24),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.inkCard,
      contentTextStyle: OdysseyType.sans(15, color: p.onInkCard),
      actionTextColor: p.accent,
      behavior: SnackBarBehavior.floating,
      shape: const StadiumBorder(),
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.input,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.hero),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: p.inkCard,
      headerForegroundColor: p.onInkCard,
    ),
    timePickerTheme: TimePickerThemeData(backgroundColor: p.surface),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.surface2,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.input,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.input,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(p.onAccent),
      side: BorderSide(color: p.input, width: 1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.foreground,
      selectionColor: p.accent.withValues(alpha: 0.45),
      selectionHandleColor: p.foreground,
    ),
    focusColor: p.accent.withValues(alpha: 0.4),
    // Plain buttons are ink, never lime: lime fails as text on light.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.foreground),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.foreground,
        side: BorderSide(color: p.input),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.foreground),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
