import 'package:material_ui/material_ui.dart';

/// Modern Hallmark "Ink" Design System for ConstructCheck
/// Inspired by ReUI / Linear / Bento Grid / Micro-interactions:
/// Airy near-white surfaces, delicate 1px hairlines, smooth rounded geometry,
/// crisp near-black primary ink, and restrained chromatic-teal live signals.
class AppTheme {
  // Core Hallmark Ink palette (matched to web_dashboard/src/tokens.css)
  static const Color bsDark = Color(0xFF141414); // --color-ink
  static const Color bsDarkSubtle = Color(0xFF262626); // --color-ink-2
  static const Color bsPrimary = Color(0xFF141414); // Crisp ReUI near-black CTA
  static const Color bsAccent = Color(0xFF0E7C73); // --color-accent (chromatic teal)
  static const Color bsAccentInk = Color(0xFFFCFCFB); // --color-accent-ink
  static const Color bsAccentSoft = Color(0xFFDCF2EF); // --color-accent-soft
  static const Color bsAccentSoftInk = Color(0xFF13423E); // --color-accent-soft-ink

  static const Color bsPrimarySoft = Color(0xFFEFEFED);
  static const Color bsPrimaryBorder = Color(0xFFD6D6D2);
  static const Color bsPrimaryText = Color(0xFF141414);

  static const Color bsSuccess = Color(0xFF0E7C73);
  static const Color bsSuccessSoft = Color(0xFFDCF2EF);
  static const Color bsSuccessBorder = Color(0xFFA7DCD5);
  static const Color bsSuccessText = Color(0xFF13423E);

  static const Color bsWarning = Color(0xFFC2590A);
  static const Color bsWarningSoft = Color(0xFFFEF0DF);
  static const Color bsWarningBorder = Color(0xFFF3CFA5);
  static const Color bsWarningText = Color(0xFF6B3206);

  static const Color bsDanger = Color(0xFFBE2626);
  static const Color bsDangerSoft = Color(0xFFFCE8E8);
  static const Color bsDangerBorder = Color(0xFFF2BABA);
  static const Color bsDangerText = Color(0xFF6E1616);

  static const Color bsInfo = Color(0xFF1E5AA8);
  static const Color bsInfoSoft = Color(0xFFE8F1FB);
  static const Color bsInfoBorder = Color(0xFFBDD5F2);
  static const Color bsInfoText = Color(0xFF15386B);

  // Backward-compatible aliases
  static const Color navyPrimary = bsDark;
  static const Color navyLight = bsDarkSubtle;
  static const Color greenSuccess = bsSuccess;
  static const Color greenSoft = bsSuccessSoft;
  static const Color orangeAction = bsWarning;
  static const Color orangeSoft = bsWarningSoft;
  static const Color redDanger = bsDanger;
  static const Color redSoft = bsDangerSoft;

  // Airy near-white light surfaces
  static const Color surfaceBg = Color(0xFFF6F6F4); // --color-paper-2
  static const Color cardHeaderBg = Color(0xFFF7F7F5);
  static const Color cardBg = Color(0xFFFCFCFB); // --color-paper
  static const Color fieldBg = Color(0xFFFCFCFB);
  static const Color wellBg = Color(0xFFEFEFED); // --color-paper-3
  static const Color inkOnDark = Color(0xFFFCFCFB);
  static const Color textPrimary = Color(0xFF141414); // --color-ink
  static const Color textSecondary = Color(0xFF5A5A58); // --color-muted
  static const Color borderSubtle = Color(0xFFE4E4E1); // --color-rule
  static const Color ruleHair = Color(0xFFEEEEEC); // --color-rule-2
  static const Color inputBorder = Color(0xFFDADAD6);

  // Contemporary rounded geometry
  static const double bsRadius = 10.0;
  static const double bsRadiusLg = 16.0;
  static const double bsRadiusXl = 20.0;

  // Airy, barely-there modern elevation
  static List<BoxShadow> get bsShadowSm => const [
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 12,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color(0x05000000),
          blurRadius: 3,
          offset: Offset(0, 1),
        ),
      ];

  static List<BoxShadow> get bsShadowHero => const [
        BoxShadow(
          color: Color(0x1A000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ];

  static ThemeData get highContrastTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: bsAccent,
      primary: bsDark,
      onPrimary: inkOnDark,
      secondary: bsAccent,
      onSecondary: inkOnDark,
      tertiary: bsSuccess,
      onTertiary: inkOnDark,
      error: bsDanger,
      onError: inkOnDark,
      surface: cardBg,
      onSurface: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBg,
      dividerTheme: const DividerThemeData(
        color: ruleHair,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bsDark,
        foregroundColor: inkOnDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: inkOnDark,
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bsRadiusLg),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: bsDark,
          foregroundColor: inkOnDark,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bsDark,
          foregroundColor: inkOnDark,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: bsDark,
          backgroundColor: cardBg,
          minimumSize: const Size(double.infinity, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: borderSubtle, width: 1),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldBg,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: const BorderSide(color: bsAccent, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: const BorderSide(color: bsDanger, width: 1.5),
        ),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        hintStyle: const TextStyle(
          color: Color(0xFF9A9A96),
          fontSize: 14,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: inkOnDark,
        unselectedLabelColor: Color(0xFFA3A39E),
        indicatorColor: bsAccent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        unselectedLabelStyle:
            TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );
  }
}
