import 'package:material_ui/material_ui.dart';

/// Bootstrap 5–inspired Design System for ConstructCheck
class AppTheme {
  // Core Bootstrap 5 semantic tokens
  static const Color bsDark = Color(0xFF212529);
  static const Color bsDarkSubtle = Color(0xFF343A40);
  static const Color bsPrimary = Color(0xFF0D6EFD);
  static const Color bsPrimarySoft = Color(0xFFCFE2FF);
  static const Color bsPrimaryBorder = Color(0xFF9EC5FE);
  static const Color bsPrimaryText = Color(0xFF052C65);

  static const Color bsSuccess = Color(0xFF198754);
  static const Color bsSuccessSoft = Color(0xFFD1E7DD);
  static const Color bsSuccessBorder = Color(0xFFA3CFBB);
  static const Color bsSuccessText = Color(0xFF0A3622);

  static const Color bsWarning = Color(0xFFFD7E14);
  static const Color bsWarningSoft = Color(0xFFFFF3CD);
  static const Color bsWarningBorder = Color(0xFFFFE69C);
  static const Color bsWarningText = Color(0xFF664D03);

  static const Color bsDanger = Color(0xFFDC3545);
  static const Color bsDangerSoft = Color(0xFFF8D7DA);
  static const Color bsDangerBorder = Color(0xFFF1AEB5);
  static const Color bsDangerText = Color(0xFF58151C);

  static const Color bsInfo = Color(0xFF0DCAF0);
  static const Color bsInfoSoft = Color(0xFFCFF4FC);
  static const Color bsInfoBorder = Color(0xFF9EEAF9);
  static const Color bsInfoText = Color(0xFF055160);

  // Backward-compatible aliases mapped to Bootstrap 5 palette
  static const Color navyPrimary = bsDark;
  static const Color navyLight = bsDarkSubtle;
  static const Color greenSuccess = bsSuccess;
  static const Color greenSoft = bsSuccessSoft;
  static const Color orangeAction = bsWarning;
  static const Color orangeSoft = bsWarningSoft;
  static const Color redDanger = bsDanger;
  static const Color redSoft = bsDangerSoft;

  static const Color surfaceBg = Color(0xFFF8F9FA); // --bs-gray-100
  static const Color cardHeaderBg = Color(0xFFF8F9FA);
  static const Color cardBg = Colors.white;
  static const Color textPrimary = Color(0xFF212529); // --bs-body-color
  static const Color textSecondary = Color(0xFF6C757D); // --bs-secondary-color
  static const Color borderSubtle = Color(0xFFDEE2E6); // --bs-border-color
  static const Color inputBorder = Color(0xFFCED4DA); // --bs-gray-400

  static const double bsRadius = 6.0;
  static const double bsRadiusLg = 8.0;

  static List<BoxShadow> get bsShadowSm => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ];

  static ThemeData get highContrastTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: bsPrimary,
      primary: bsPrimary,
      onPrimary: Colors.white,
      secondary: bsDark,
      onSecondary: Colors.white,
      tertiary: bsSuccess,
      onTertiary: Colors.white,
      error: bsDanger,
      onError: Colors.white,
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
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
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
          backgroundColor: bsPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bsPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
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
          backgroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: Color(0xFF6C757D), width: 1),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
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
          borderSide: const BorderSide(color: bsPrimary, width: 2),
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
          color: Color(0xFFADB5BD),
          fontSize: 14,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Color(0xFFADB5BD),
        indicatorColor: bsPrimary,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );
  }
}
