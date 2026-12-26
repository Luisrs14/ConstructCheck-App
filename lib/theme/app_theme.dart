import 'package:material_ui/material_ui.dart';

/// Hallmark Formwork (cast pour) Design System for ConstructCheck
/// Unified with web_dashboard/src/tokens.css:
/// Warm concrete paper, light concrete plates, near-black architectural ink,
/// square cast edges (0 radius), hard offset shadows, and one safety-orange signal.
class AppTheme {
  // Core Formwork palette (matched to OKLCH tokens in web_dashboard)
  static const Color bsDark = Color(0xFF18191C); // --color-ink
  static const Color bsDarkSubtle = Color(0xFF2B2D32); // --color-dark-surface
  static const Color bsPrimary = Color(0xFFEB6414); // --color-accent (safety orange)
  static const Color bsAccentInk = Color(0xFF18191C); // --color-accent-ink
  static const Color bsPrimarySoft = Color(0xFFF2D6C2);
  static const Color bsPrimaryBorder = Color(0xFF7A3408);
  static const Color bsPrimaryText = Color(0xFF5A2506);

  static const Color bsSuccess = Color(0xFF17663D); // --color-success-solid
  static const Color bsSuccessSoft = Color(0xFFD2E4D7); // --color-success-bg
  static const Color bsSuccessBorder = Color(0xFF134E2E);
  static const Color bsSuccessText = Color(0xFF103F25); // --color-success-ink

  static const Color bsWarning = Color(0xFFEB6414);
  static const Color bsWarningSoft = Color(0xFFEDE0BC); // --color-warn-bg
  static const Color bsWarningBorder = Color(0xFF5A4008);
  static const Color bsWarningText = Color(0xFF473105); // --color-warn-ink

  static const Color bsDanger = Color(0xFFA82020); // --color-error
  static const Color bsDangerSoft = Color(0xFFEED3D0); // --color-danger-bg
  static const Color bsDangerBorder = Color(0xFF6B1414);
  static const Color bsDangerText = Color(0xFF5E1111); // --color-danger-ink

  static const Color bsInfo = Color(0xFF28558F); // --color-info-solid
  static const Color bsInfoSoft = Color(0xFFD2DEE8); // --color-info-bg
  static const Color bsInfoBorder = Color(0xFF1A3A61);
  static const Color bsInfoText = Color(0xFF153152); // --color-info-ink

  // Backward-compatible aliases mapped to Formwork tokens
  static const Color navyPrimary = bsDark;
  static const Color navyLight = bsDarkSubtle;
  static const Color greenSuccess = bsSuccess;
  static const Color greenSoft = bsSuccessSoft;
  static const Color orangeAction = bsWarning;
  static const Color orangeSoft = bsWarningSoft;
  static const Color redDanger = bsDanger;
  static const Color redSoft = bsDangerSoft;

  // Cast concrete surfaces (zero pure #fff or #000)
  static const Color surfaceBg = Color(0xFFDAD7D0); // --color-paper (warm concrete)
  static const Color cardHeaderBg = Color(0xFFCFCCC4); // --color-paper-2
  static const Color cardBg = Color(0xFFEBE8E1); // --color-plate
  static const Color fieldBg = Color(0xFFF3F1EC); // --color-surface-field
  static const Color inkOnDark = Color(0xFFF3F1EC); // --color-plate-ink
  static const Color textPrimary = Color(0xFF18191C); // --color-ink
  static const Color textSecondary = Color(0xFF4B4944); // --color-muted
  static const Color borderSubtle = Color(0xFF9E9B92); // --color-rule
  static const Color inputBorder = Color(0xFF18191C);

  // Square cast edges (Formwork: concrete is cast against straight boards)
  static const double bsRadius = 0.0;
  static const double bsRadiusLg = 0.0;

  // Hard offset cast shadow (never blurred)
  static List<BoxShadow> get bsShadowSm => const [
        BoxShadow(
          color: bsDark,
          blurRadius: 0,
          offset: Offset(4, 4),
        ),
      ];

  static ThemeData get highContrastTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: bsPrimary,
      primary: bsDark,
      onPrimary: inkOnDark,
      secondary: bsPrimary,
      onSecondary: bsAccentInk,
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
        color: borderSubtle,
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
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: bsDark, width: 2),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: bsPrimary,
          foregroundColor: bsAccentInk,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: bsDark, width: 2),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bsDark,
          foregroundColor: inkOnDark,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: bsDark, width: 2),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: bsDark,
          backgroundColor: cardHeaderBg,
          minimumSize: const Size(double.infinity, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: bsDark, width: 2),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: fieldBg,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: bsDark, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: bsDark, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: bsPrimary, width: 2.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: bsDanger, width: 2),
        ),
        labelStyle: TextStyle(
          color: textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        hintStyle: TextStyle(
          color: Color(0xFF737068),
          fontSize: 14,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: inkOnDark,
        unselectedLabelColor: Color(0xFFB3B0A7),
        indicatorColor: bsPrimary,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle:
            TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );
  }
}
