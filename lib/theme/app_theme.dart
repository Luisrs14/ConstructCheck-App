import 'package:material_ui/material_ui.dart';

/// Strict 8-point spacing scale (Step 4: 8-point spacing).
abstract final class AppSpace {
  static const double s8 = 8.0;
  static const double s16 = 16.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
  static const double s48 = 48.0;
  static const double screenMargin = 16.0;
}

/// Consolidated 4-step typography scale (Step 5: Type scale).
/// One typeface (`Epilogue`), two weights (`w400` Regular, `w600` SemiBold),
/// line height strictly between 1.2 and 1.45.
abstract final class AppType {
  static TextStyle get title => TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.4,
        color: AppTheme.textPrimary,
      );

  static TextStyle get headline => TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.28,
        letterSpacing: -0.2,
        color: AppTheme.textPrimary,
      );

  static TextStyle get body => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: AppTheme.textPrimary,
      );

  static TextStyle get bodyStrong => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: AppTheme.textPrimary,
      );

  static TextStyle get caption => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: AppTheme.textSecondary,
      );

  static TextStyle get captionStrong => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: AppTheme.textPrimary,
      );
}

/// Dual-Mode Design System for ConstructCheck (Unslop 6-Step Craft):
/// - 60% neutral surface (`#F4F5F7` Cosmic Light / `#0F1218` Dusk)
/// - 30% crisp opaque cards (`#FFFFFF` Light / `#161A23` Dusk, hairline 1px borders, no drop shadows)
/// - 10% single brand cobalt accent (`#2563EB` Light / `#3B82F6` Dusk) for primary CTA & active states
/// - Floating controls use Liquid Glass; modals & sheets remain 100% solid opaque.
class AppTheme {
  static bool _isDusk = false;

  static bool get isDusk => _isDusk;

  static void setDusk(bool dusk) {
    _isDusk = dusk;
  }

  // 10% Brand Accent — reserved for primary CTA, active states & key progress
  static Color get bsAccent =>
      _isDusk ? const Color(0xFF3B82F6) : const Color(0xFF2563EB);
  static Color get bsAccentInk => const Color(0xFFFFFFFF);
  static Color get bsAccentSoft =>
      _isDusk ? const Color(0xFF1A2842) : const Color(0xFFEFF6FF);
  static Color get bsAccentSoftInk =>
      _isDusk ? const Color(0xFFBFDBFE) : const Color(0xFF1D4ED8);

  // Primary CTA solid token (10% accent, WCAG AA >= 5.1:1 with white ink)
  static Color get bsDark => bsAccent;
  static Color get bsDarkSubtle =>
      _isDusk ? const Color(0xFF2563EB) : const Color(0xFF1D4ED8);
  static Color get bsPrimary => bsAccent;

  static Color get bsPrimarySoft =>
      _isDusk ? const Color(0xFF1E2330) : const Color(0xFFEEF0F4);
  static Color get bsPrimaryBorder =>
      _isDusk ? const Color(0xFF2D3446) : const Color(0xFFD1D5DB);
  static Color get bsPrimaryText => textPrimary;

  // Muted semantic signals (never compete with primary CTA; WCAG AA >= 4.5:1)
  static Color get bsSuccess =>
      _isDusk ? const Color(0xFF34D399) : const Color(0xFF15803D);
  static Color get bsSuccessSoft =>
      _isDusk ? const Color(0xFF132A22) : const Color(0xFFF0FDF4);
  static Color get bsSuccessBorder =>
      _isDusk ? const Color(0xFF1E4738) : const Color(0xFFBBF7D0);
  static Color get bsSuccessText =>
      _isDusk ? const Color(0xFFA7F3D0) : const Color(0xFF166534);

  static Color get bsWarning =>
      _isDusk ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  static Color get bsWarningSoft =>
      _isDusk ? const Color(0xFF2C2213) : const Color(0xFFFFFBEB);
  static Color get bsWarningBorder =>
      _isDusk ? const Color(0xFF4D3B1D) : const Color(0xFFFDE68A);
  static Color get bsWarningText =>
      _isDusk ? const Color(0xFFFDE68A) : const Color(0xFF92400E);

  static Color get bsDanger =>
      _isDusk ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  static Color get bsDangerSoft =>
      _isDusk ? const Color(0xFF2E171B) : const Color(0xFFFEF2F2);
  static Color get bsDangerBorder =>
      _isDusk ? const Color(0xFF54242B) : const Color(0xFFFECACA);
  static Color get bsDangerText =>
      _isDusk ? const Color(0xFFFECACA) : const Color(0xFF991B1B);

  static Color get bsInfo => bsAccent;
  static Color get bsInfoSoft => bsAccentSoft;
  static Color get bsInfoBorder =>
      _isDusk ? const Color(0xFF273E66) : const Color(0xFFBFDBFE);
  static Color get bsInfoText => bsAccentSoftInk;

  // Backward-compatible aliases
  static Color get navyPrimary => bsAccent;
  static Color get navyLight => bsDarkSubtle;
  static Color get greenSuccess => bsSuccess;
  static Color get greenSoft => bsSuccessSoft;
  static Color get orangeAction => bsWarning;
  static Color get orangeSoft => bsWarningSoft;
  static Color get redDanger => bsDanger;
  static Color get redSoft => bsDangerSoft;

  // 60% Neutral Surface + 30% Solid Opaque Cards
  static Color get surfaceBg =>
      _isDusk ? const Color(0xFF0F1218) : const Color(0xFFF4F5F7);
  static Color get cardHeaderBg =>
      _isDusk ? const Color(0xFF1A1F2A) : const Color(0xFFF9FAFB);
  static Color get cardBg =>
      _isDusk ? const Color(0xFF161A23) : const Color(0xFFFFFFFF);
  static Color get fieldBg =>
      _isDusk ? const Color(0xFF12161E) : const Color(0xFFFFFFFF);
  static Color get wellBg =>
      _isDusk ? const Color(0xFF1F2430) : const Color(0xFFEEF0F4);
  static Color get inkOnDark => const Color(0xFFFFFFFF);
  static Color get textPrimary =>
      _isDusk ? const Color(0xFFF3F4F6) : const Color(0xFF111827);
  static Color get textSecondary =>
      _isDusk ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
  static Color get borderSubtle =>
      _isDusk ? const Color(0xFF282E3D) : const Color(0xFFE5E7EB);
  static Color get ruleHair =>
      _isDusk ? const Color(0xFF202532) : const Color(0xFFF0F2F5);
  static Color get inputBorder =>
      _isDusk ? const Color(0xFF32394A) : const Color(0xFFD1D5DB);

  // Liquid Glass tokens — strictly for floating controls (never modal cards)
  static Color get glassSurface => _isDusk
      ? const Color(0xFF1D2230).withValues(alpha: 0.76)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.78);
  static Color get glassBorder => _isDusk
      ? const Color(0xFFFFFFFF).withValues(alpha: 0.14)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.88);
  static Color get glassOuterBorder => _isDusk
      ? const Color(0xFF363E52).withValues(alpha: 0.75)
      : const Color(0xFFD1D5DB).withValues(alpha: 0.75);

  // Concentric 8-point radii
  static const double bsRadius = 12.0;
  static const double bsRadiusLg = 16.0;
  static const double bsRadiusXl = 24.0;

  // Step 6: No drop shadows — crisp hairline borders & surface contrast
  static List<BoxShadow> get bsShadowSm => const [];
  static List<BoxShadow> get bsShadowHero => const [];

  static ThemeData get highContrastTheme =>
      _isDusk ? duskTheme : cosmicLightTheme;

  static ThemeData get cosmicLightTheme => _buildTheme(isDusk: false);
  static ThemeData get duskTheme => _buildTheme(isDusk: true);

  static ThemeData _buildTheme({required bool isDusk}) {
    final prev = _isDusk;
    _isDusk = isDusk;

    final colorScheme = ColorScheme(
      brightness: isDusk ? Brightness.dark : Brightness.light,
      primary: bsAccent,
      onPrimary: inkOnDark,
      secondary: bsAccent,
      onSecondary: bsAccentInk,
      error: bsDanger,
      onError: inkOnDark,
      surface: cardBg,
      onSurface: textPrimary,
    );

    final textTheme = TextTheme(
      headlineLarge: AppType.title,
      headlineMedium: AppType.title,
      headlineSmall: AppType.headline,
      titleLarge: AppType.headline,
      titleMedium: AppType.headline,
      titleSmall: AppType.bodyStrong,
      bodyLarge: AppType.body,
      bodyMedium: AppType.body,
      bodySmall: AppType.caption,
      labelLarge: AppType.bodyStrong,
      labelMedium: AppType.captionStrong,
      labelSmall: AppType.caption,
    );

    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'Epilogue',
      brightness: isDusk ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: surfaceBg,
      canvasColor: cardBg,
      iconTheme: IconThemeData(color: textPrimary, size: 22),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: textPrimary,
        ),
      ),
      // Modals & bottom sheets are ALWAYS 100% solid opaque (never translucent)
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bsRadiusXl),
          side: BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(bsRadiusXl),
          ),
          side: BorderSide(color: borderSubtle, width: 1),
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
        titleTextStyle: AppType.headline,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bsRadiusLg),
          side: BorderSide(color: borderSubtle, width: 1),
        ),
        margin: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: bsAccent,
          foregroundColor: inkOnDark,
          disabledBackgroundColor: wellBg,
          disabledForegroundColor: textSecondary,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: 12,
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bsRadius),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bsAccent,
          foregroundColor: inkOnDark,
          disabledBackgroundColor: wellBg,
          disabledForegroundColor: textSecondary,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: 12,
          ),
          textStyle: const TextStyle(
            fontSize: 14,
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
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: 12,
          ),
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
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: bsAccent,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardBg,
        selectedColor: bsAccent,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        side: BorderSide(color: borderSubtle, width: 1),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        elevation: 0,
        pressElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldBg,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: 14,
        ),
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
          borderSide: BorderSide(color: bsAccent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(bsRadius),
          borderSide: BorderSide(color: bsDanger, width: 1.5),
        ),
        labelStyle: AppType.caption.copyWith(fontSize: 13),
        hintStyle: AppType.body.copyWith(
          color: textSecondary.withValues(alpha: 0.72),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: bsAccent,
        unselectedLabelColor: textSecondary,
        indicatorColor: bsAccent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w400, fontSize: 14),
      ),
    );

    _isDusk = prev;
    return theme;
  }
}
