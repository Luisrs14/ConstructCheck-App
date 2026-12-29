import 'package:material_ui/material_ui.dart';

/// Dual-Mode Hallmark Design System for ConstructCheck:
/// 1. "Cosmic Light" (Hallmark Ink — crisp snow paper + near-black ink + chromatic teal)
/// 2. "Dusk" (Hallmark Dusk — twilight slate + warm ivory ink + periwinkle & apricot signals)
class AppTheme {
  static bool _isDusk = false;

  static bool get isDusk => _isDusk;

  static void setDusk(bool dusk) {
    _isDusk = dusk;
  }

  // Primary CTA / Chrome surface (near-black in Cosmic Light, periwinkle in Dusk)
  static Color get bsDark =>
      _isDusk ? const Color(0xFFA5A8F6) : const Color(0xFF141414);
  static Color get bsDarkSubtle =>
      _isDusk ? const Color(0xFF222430) : const Color(0xFF262626);
  static Color get bsPrimary => bsDark;

  // Brand live accent (chromatic teal in Cosmic Light, periwinkle in Dusk)
  static Color get bsAccent =>
      _isDusk ? const Color(0xFFA5A8F6) : const Color(0xFF0E7C73);
  static Color get bsAccentInk =>
      _isDusk ? const Color(0xFF141528) : const Color(0xFFFCFCFB);
  static Color get bsAccentSoft =>
      _isDusk ? const Color(0xFF242640) : const Color(0xFFDCF2EF);
  static Color get bsAccentSoftInk =>
      _isDusk ? const Color(0xFFDFDFFA) : const Color(0xFF13423E);

  static Color get bsPrimarySoft =>
      _isDusk ? const Color(0xFF222430) : const Color(0xFFEFEFED);
  static Color get bsPrimaryBorder =>
      _isDusk ? const Color(0xFF333648) : const Color(0xFFD6D6D2);
  static Color get bsPrimaryText => textPrimary;

  // Semantic signal pills (WCAG AA >= 5.5:1 in both Cosmic Light & Dusk)
  static Color get bsSuccess =>
      _isDusk ? const Color(0xFFA5A8F6) : const Color(0xFF0E7C73);
  static Color get bsSuccessSoft =>
      _isDusk ? const Color(0xFF242640) : const Color(0xFFDCF2EF);
  static Color get bsSuccessBorder =>
      _isDusk ? const Color(0xFF42466B) : const Color(0xFFA7DCD5);
  static Color get bsSuccessText =>
      _isDusk ? const Color(0xFFDFDFFA) : const Color(0xFF13423E);

  static Color get bsWarning =>
      _isDusk ? const Color(0xFFEBB98A) : const Color(0xFFC2590A);
  static Color get bsWarningSoft =>
      _isDusk ? const Color(0xFF31261B) : const Color(0xFFFEF0DF);
  static Color get bsWarningBorder =>
      _isDusk ? const Color(0xFF5A4530) : const Color(0xFFF3CFA5);
  static Color get bsWarningText =>
      _isDusk ? const Color(0xFFF2C89D) : const Color(0xFF6B3206);

  static Color get bsDanger =>
      _isDusk ? const Color(0xFFEF9E9E) : const Color(0xFFBE2626);
  static Color get bsDangerSoft =>
      _isDusk ? const Color(0xFF331D21) : const Color(0xFFFCE8E8);
  static Color get bsDangerBorder =>
      _isDusk ? const Color(0xFF61333B) : const Color(0xFFF2BABA);
  static Color get bsDangerText =>
      _isDusk ? const Color(0xFFF7B8B8) : const Color(0xFF6E1616);

  static Color get bsInfo =>
      _isDusk ? const Color(0xFFA5B8F6) : const Color(0xFF1E5AA8);
  static Color get bsInfoSoft =>
      _isDusk ? const Color(0xFF20253A) : const Color(0xFFE8F1FB);
  static Color get bsInfoBorder =>
      _isDusk ? const Color(0xFF3A4469) : const Color(0xFFBDD5F2);
  static Color get bsInfoText =>
      _isDusk ? const Color(0xFFD2DCFA) : const Color(0xFF15386B);

  // Backward-compatible aliases
  static Color get navyPrimary => bsDark;
  static Color get navyLight => bsDarkSubtle;
  static Color get greenSuccess => bsSuccess;
  static Color get greenSoft => bsSuccessSoft;
  static Color get orangeAction => bsWarning;
  static Color get orangeSoft => bsWarningSoft;
  static Color get redDanger => bsDanger;
  static Color get redSoft => bsDangerSoft;

  // Surfaces & Typography (Hallmark Ink light vs Hallmark Dusk twilight slate)
  static Color get surfaceBg =>
      _isDusk ? const Color(0xFF13141B) : const Color(0xFFF6F6F4);
  static Color get cardHeaderBg =>
      _isDusk ? const Color(0xFF1E202B) : const Color(0xFFF7F7F5);
  static Color get cardBg =>
      _isDusk ? const Color(0xFF1A1B24) : const Color(0xFFFCFCFB);
  static Color get fieldBg =>
      _isDusk ? const Color(0xFF13141B) : const Color(0xFFFCFCFB);
  static Color get wellBg =>
      _isDusk ? const Color(0xFF222430) : const Color(0xFFEFEFED);
  static Color get inkOnDark =>
      _isDusk ? const Color(0xFF141528) : const Color(0xFFFCFCFB);
  static Color get textPrimary =>
      _isDusk ? const Color(0xFFF4F1EC) : const Color(0xFF141414);
  static Color get textSecondary =>
      _isDusk ? const Color(0xFF999DB5) : const Color(0xFF5A5A58);
  static Color get borderSubtle =>
      _isDusk ? const Color(0xFF2E3140) : const Color(0xFFE4E4E1);
  static Color get ruleHair =>
      _isDusk ? const Color(0xFF252734) : const Color(0xFFEEEEEC);
  static Color get inputBorder =>
      _isDusk ? const Color(0xFF34384A) : const Color(0xFFDADAD6);

  // Contemporary rounded geometry
  static const double bsRadius = 10.0;
  static const double bsRadiusLg = 16.0;
  static const double bsRadiusXl = 20.0;

  // Elevation (Shadows OFF in Dusk per Hallmark dark-mode discipline)
  static List<BoxShadow> get bsShadowSm => _isDusk
      ? const []
      : const [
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

  static List<BoxShadow> get bsShadowHero => _isDusk
      ? const []
      : const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ];

  static ThemeData get highContrastTheme =>
      _isDusk ? duskTheme : cosmicLightTheme;

  static ThemeData get cosmicLightTheme => _buildTheme(isDusk: false);
  static ThemeData get duskTheme => _buildTheme(isDusk: true);

  static ThemeData _buildTheme({required bool isDusk}) {
    final prev = _isDusk;
    _isDusk = isDusk;

    final colorScheme = ColorScheme(
      brightness: isDusk ? Brightness.dark : Brightness.light,
      primary: bsDark,
      onPrimary: inkOnDark,
      secondary: bsAccent,
      onSecondary: bsAccentInk,
      error: bsDanger,
      onError: inkOnDark,
      surface: cardBg,
      onSurface: textPrimary,
    );

    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'Epilogue',
      brightness: isDusk ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBg,
      canvasColor: cardBg,
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bsRadiusLg),
          side: BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: ruleHair,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bsRadiusLg),
          side: BorderSide(color: borderSubtle, width: 1),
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
          foregroundColor: textPrimary,
          backgroundColor: cardBg,
          minimumSize: const Size(double.infinity, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: borderSubtle, width: 1),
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
          borderSide: BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: BorderSide(color: bsAccent, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: BorderSide(color: bsDanger, width: 1.5),
        ),
        labelStyle: TextStyle(
          color: textSecondary,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        hintStyle: TextStyle(
          color: textSecondary.withValues(alpha: 0.7),
          fontSize: 14,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: textPrimary,
        unselectedLabelColor: textSecondary,
        indicatorColor: bsAccent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );

    _isDusk = prev;
    return theme;
  }
}
