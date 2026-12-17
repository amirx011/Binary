import 'package:material_ui/material_ui.dart';

/// Colour tokens for the app. Two palettes ship: a warm paper light theme and
/// a deep teal dark theme. Widgets read the active palette from the theme via
/// `context.palette`, so switching brightness never needs to rebuild strings.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.paper,
    required this.paperDeep,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.line,
    required this.brand,
    required this.brandDark,
    required this.brandSoft,
    required this.heroFrom,
    required this.heroTo,
    required this.onHero,
    required this.accent,
    required this.accentSoft,
    required this.danger,
    required this.dangerSoft,
    required this.shadow,
  });

  final Brightness brightness;
  final Color paper;
  final Color paperDeep;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color line;
  final Color brand;
  final Color brandDark;
  final Color brandSoft;
  final Color heroFrom;
  final Color heroTo;
  final Color onHero;
  final Color accent;
  final Color accentSoft;
  final Color danger;
  final Color dangerSoft;
  final Color shadow;

  bool get isDark => brightness == Brightness.dark;

  static const dark = AppPalette(
    brightness: Brightness.dark,
    paper: Color(0xFF120E1A),
    paperDeep: Color(0xFF171122),
    surface: Color(0xFF1A1426),
    surfaceMuted: Color(0xFF221A33),
    ink: Color(0xFFF0EBFA),
    inkSoft: Color(0xFFB7ACC9),
    inkFaint: Color(0xFF8B80A0),
    line: Color(0xFF2E2542),
    brand: Color(0xFFC3A9F7),
    brandDark: Color(0xFFA98BE8),
    brandSoft: Color(0xFF291E3F),
    heroFrom: Color(0xFFBFA5F3),
    heroTo: Color(0xFF9A7BDD),
    onHero: Color(0xFF231539),
    accent: Color(0xFFEFB98F),
    accentSoft: Color(0xFF2B2119),
    danger: Color(0xFFF49A94),
    dangerSoft: Color(0xFF351F22),
    shadow: Color(0xFF000000),
  );

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? paper,
    Color? paperDeep,
    Color? surface,
    Color? surfaceMuted,
    Color? ink,
    Color? inkSoft,
    Color? inkFaint,
    Color? line,
    Color? brand,
    Color? brandDark,
    Color? brandSoft,
    Color? heroFrom,
    Color? heroTo,
    Color? onHero,
    Color? accent,
    Color? accentSoft,
    Color? danger,
    Color? dangerSoft,
    Color? shadow,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      paper: paper ?? this.paper,
      paperDeep: paperDeep ?? this.paperDeep,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      inkFaint: inkFaint ?? this.inkFaint,
      line: line ?? this.line,
      brand: brand ?? this.brand,
      brandDark: brandDark ?? this.brandDark,
      brandSoft: brandSoft ?? this.brandSoft,
      heroFrom: heroFrom ?? this.heroFrom,
      heroTo: heroTo ?? this.heroTo,
      onHero: onHero ?? this.onHero,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      paper: mix(paper, other.paper),
      paperDeep: mix(paperDeep, other.paperDeep),
      surface: mix(surface, other.surface),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      inkFaint: mix(inkFaint, other.inkFaint),
      line: mix(line, other.line),
      brand: mix(brand, other.brand),
      brandDark: mix(brandDark, other.brandDark),
      brandSoft: mix(brandSoft, other.brandSoft),
      heroFrom: mix(heroFrom, other.heroFrom),
      heroTo: mix(heroTo, other.heroTo),
      onHero: mix(onHero, other.onHero),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

ThemeData buildAppTheme() {
  const p = AppPalette.dark;
  final base = ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: 'Vazirmatn',
    colorScheme: ColorScheme(
      brightness: p.brightness,
      primary: p.brand,
      onPrimary: const Color(0xFF160B33),
      primaryContainer: p.brandSoft,
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: const Color(0xFF2A1A08),
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.accent,
      tertiary: p.brandDark,
      onTertiary: Colors.white,
      error: p.danger,
      onError: const Color(0xFF2A0906),
      errorContainer: p.dangerSoft,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.ink,
      surfaceContainerHighest: p.surfaceMuted,
      onSurfaceVariant: p.inkSoft,
      outline: p.line,
      outlineVariant: p.paperDeep,
      shadow: p.shadow,
      scrim: p.shadow,
      inverseSurface: p.ink,
      onInverseSurface: p.paper,
    ),
  );

  final text = base.textTheme.apply(
    fontFamily: 'Vazirmatn',
    bodyColor: p.ink,
    displayColor: p.ink,
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radius.circular(13)),
    borderSide: BorderSide(color: p.line),
  );

  return base.copyWith(
    extensions: <ThemeExtension<dynamic>>[p],
    scaffoldBackgroundColor: p.paper,
    canvasColor: p.paper,
    splashFactory: InkSparkle.splashFactory,
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.3,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      bodyLarge: text.bodyLarge?.copyWith(height: 1.7),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.65),
      labelLarge: text.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      border: inputBorder,
      enabledBorder: inputBorder,
      disabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: p.brand, width: 1.6),
      ),
      errorBorder: inputBorder.copyWith(borderSide: BorderSide(color: p.danger)),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: p.danger, width: 1.6),
      ),
      labelStyle: TextStyle(
        color: p.inkSoft,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      floatingLabelStyle: TextStyle(
        color: p.brand,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(
        color: p.inkFaint,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      errorStyle: TextStyle(
        color: p.danger,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.brand,
        foregroundColor: const Color(0xFF160B33),
        disabledBackgroundColor: p.brand.withValues(alpha: 0.30),
        disabledForegroundColor:
            const Color(0xFF160B33).withValues(alpha: 0.55),
        minimumSize: const Size.fromHeight(54),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.brand,
        textStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.inkSoft,
        highlightColor: p.brandSoft,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return p.brandSoft;
          }
          return p.surfaceMuted;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return p.brand;
          }
          return p.inkSoft;
        }),
        side: WidgetStatePropertyAll(BorderSide(color: p.line)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: p.surfaceMuted,
      selectedColor: p.brandSoft,
      side: BorderSide(color: p.line),
      labelStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 12,
        color: p.inkSoft,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: p.brand,
      ),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surfaceMuted,
      actionTextColor: p.brand,
      contentTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        color: p.ink,
        fontSize: 13.5,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        color: p.paper,
        fontSize: 12,
      ),
      waitDuration: const Duration(milliseconds: 400),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.brand,
      linearTrackColor: p.paperDeep,
      circularTrackColor: p.line,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.inkFaint.withValues(alpha: 0.45)),
      radius: const Radius.circular(8),
    ),
  );
}
