import 'package:material_ui/material_ui.dart';

/// Available visual themes across ConstructCheck (App & Web):
/// 1. `cosmicLight`: Clean alabaster + crisp opaque white + solid cobalt accent
/// 2. `dusk`: Deep slate + solid charcoal cards + solid cobalt accent
/// 3. `closewise`: Hallmark Dusk ("Closewise") — twilight slate + warm ivory ink
///    + periwinkle (`#A5A8F6`) primary accent + apricot (`#EBB98A`) open signal
enum AppThemeMode {
  cosmicLight('light', 'Cosmic Light'),
  dusk('dark', 'Dusk'),
  closewise('closewise', 'Closewise');

  final String storageKey;
  final String label;

  const AppThemeMode(this.storageKey, this.label);

  bool get isDark => this != AppThemeMode.cosmicLight;

  static AppThemeMode fromStorageKey(String? raw, {bool legacyDusk = false}) {
    return switch (raw) {
      'closewise' => AppThemeMode.closewise,
      'dark' => AppThemeMode.dusk,
      'light' => AppThemeMode.cosmicLight,
      _ => legacyDusk ? AppThemeMode.dusk : AppThemeMode.cosmicLight,
    };
  }
}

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

/// Tri-Mode Design System for ConstructCheck (Unslop 6-Step Craft + Hallmark):
/// - `Cosmic Light`: Alabaster 60% / Opaque White 30% / Solid Cobalt 10%
/// - `Dusk`: Deep Slate 60% / Opaque Charcoal 30% / Solid Cobalt 10%
/// - `Closewise` (Hallmark): Twilight Slate 60% / Opaque Slate 30% / Periwinkle & Apricot 10%
/// - Floating controls use Liquid Glass; all modals & sheets remain 100% solid opaque.
class AppTheme {
  static AppThemeMode _mode = AppThemeMode.cosmicLight;

  static AppThemeMode get mode => _mode;
  static bool get isDusk => _mode.isDark;
  static bool get isClosewise => _mode == AppThemeMode.closewise;

  static void setMode(AppThemeMode mode) {
    _mode = mode;
  }

  static void setDusk(bool dusk) {
    _mode = dusk ? AppThemeMode.dusk : AppThemeMode.cosmicLight;
  }

  // 10% Brand Accent — reserved for primary CTA, active states & key progress
  static Color get bsAccent => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF2563EB),
        AppThemeMode.dusk => const Color(0xFF3B82F6),
        AppThemeMode.closewise => const Color(0xFFA5A8F6),
      };

  static Color get bsAccentInk => switch (_mode) {
        AppThemeMode.closewise => const Color(0xFF141528),
        _ => const Color(0xFFFFFFFF),
      };

  static Color get bsAccentSoft => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFEFF6FF),
        AppThemeMode.dusk => const Color(0xFF1A2842),
        AppThemeMode.closewise => const Color(0xFF232642),
      };

  static Color get bsAccentSoftInk => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF1D4ED8),
        AppThemeMode.dusk => const Color(0xFFBFDBFE),
        AppThemeMode.closewise => const Color(0xFFDFDFFA),
      };

  // Primary CTA solid token (WCAG AA >= 5.1:1 in every mode)
  static Color get bsDark => bsAccent;
  static Color get bsDarkSubtle => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF1D4ED8),
        AppThemeMode.dusk => const Color(0xFF2563EB),
        AppThemeMode.closewise => const Color(0xFFBCC0FA),
      };
  static Color get bsPrimary => bsAccent;

  static Color get bsPrimarySoft => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFEEF0F4),
        AppThemeMode.dusk => const Color(0xFF1E2330),
        AppThemeMode.closewise => const Color(0xFF232738),
      };
  static Color get bsPrimaryBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFD1D5DB),
        AppThemeMode.dusk => const Color(0xFF2D3446),
        AppThemeMode.closewise => const Color(0xFF353B52),
      };
  static Color get bsPrimaryText => textPrimary;

  // Muted semantic signals (Closewise uses periwinkle for matched/done & apricot for open/warn)
  static Color get bsSuccess => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF15803D),
        AppThemeMode.dusk => const Color(0xFF34D399),
        AppThemeMode.closewise => const Color(0xFFA5A8F6),
      };
  static Color get bsSuccessSoft => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFF0FDF4),
        AppThemeMode.dusk => const Color(0xFF132A22),
        AppThemeMode.closewise => const Color(0xFF232642),
      };
  static Color get bsSuccessBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFBBF7D0),
        AppThemeMode.dusk => const Color(0xFF1E4738),
        AppThemeMode.closewise => const Color(0xFF42466B),
      };
  static Color get bsSuccessText => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF166534),
        AppThemeMode.dusk => const Color(0xFFA7F3D0),
        AppThemeMode.closewise => const Color(0xFFDFDFFA),
      };

  static Color get bsWarning => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFB45309),
        AppThemeMode.dusk => const Color(0xFFFBBF24),
        AppThemeMode.closewise => const Color(0xFFEBB98A),
      };
  static Color get bsWarningSoft => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFFFBEB),
        AppThemeMode.dusk => const Color(0xFF2C2213),
        AppThemeMode.closewise => const Color(0xFF2E241C),
      };
  static Color get bsWarningBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFDE68A),
        AppThemeMode.dusk => const Color(0xFF4D3B1D),
        AppThemeMode.closewise => const Color(0xFF5A4530),
      };
  static Color get bsWarningText => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF92400E),
        AppThemeMode.dusk => const Color(0xFFFDE68A),
        AppThemeMode.closewise => const Color(0xFFF2C89D),
      };

  static Color get bsDanger => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFDC2626),
        AppThemeMode.dusk => const Color(0xFFF87171),
        AppThemeMode.closewise => const Color(0xFFF0A2A2),
      };
  static Color get bsDangerSoft => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFEF2F2),
        AppThemeMode.dusk => const Color(0xFF2E171B),
        AppThemeMode.closewise => const Color(0xFF331D22),
      };
  static Color get bsDangerBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFECACA),
        AppThemeMode.dusk => const Color(0xFF54242B),
        AppThemeMode.closewise => const Color(0xFF61333C),
      };
  static Color get bsDangerText => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF991B1B),
        AppThemeMode.dusk => const Color(0xFFFECACA),
        AppThemeMode.closewise => const Color(0xFFF7B8B8),
      };

  static Color get bsInfo => bsAccent;
  static Color get bsInfoSoft => bsAccentSoft;
  static Color get bsInfoBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFBFDBFE),
        AppThemeMode.dusk => const Color(0xFF273E66),
        AppThemeMode.closewise => const Color(0xFF42466B),
      };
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

  // 60% Neutral Surface + 30% Solid Opaque Cards (alpha == 1.0 ALWAYS)
  static Color get surfaceBg => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFF4F5F7),
        AppThemeMode.dusk => const Color(0xFF0F1218),
        AppThemeMode.closewise => const Color(0xFF12141E),
      };
  static Color get cardHeaderBg => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFF9FAFB),
        AppThemeMode.dusk => const Color(0xFF1A1F2A),
        AppThemeMode.closewise => const Color(0xFF1F2232),
      };
  static Color get cardBg => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFFFFFF),
        AppThemeMode.dusk => const Color(0xFF161A23),
        AppThemeMode.closewise => const Color(0xFF1A1D2B),
      };
  static Color get fieldBg => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFFFFFFF),
        AppThemeMode.dusk => const Color(0xFF12161E),
        AppThemeMode.closewise => const Color(0xFF141723),
      };
  static Color get wellBg => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFEEF0F4),
        AppThemeMode.dusk => const Color(0xFF1F2430),
        AppThemeMode.closewise => const Color(0xFF232738),
      };
  static Color get inkOnDark => bsAccentInk;
  static Color get textPrimary => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF111827),
        AppThemeMode.dusk => const Color(0xFFF3F4F6),
        AppThemeMode.closewise => const Color(0xFFF4F1EC),
      };
  static Color get textSecondary => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFF6B7280),
        AppThemeMode.dusk => const Color(0xFF9CA3AF),
        AppThemeMode.closewise => const Color(0xFF9DA2BC),
      };
  static Color get borderSubtle => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFE5E7EB),
        AppThemeMode.dusk => const Color(0xFF282E3D),
        AppThemeMode.closewise => const Color(0xFF2E3347),
      };
  static Color get ruleHair => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFF0F2F5),
        AppThemeMode.dusk => const Color(0xFF202532),
        AppThemeMode.closewise => const Color(0xFF25293A),
      };
  static Color get inputBorder => switch (_mode) {
        AppThemeMode.cosmicLight => const Color(0xFFD1D5DB),
        AppThemeMode.dusk => const Color(0xFF32394A),
        AppThemeMode.closewise => const Color(0xFF383E56),
      };

  // Liquid Glass tokens — strictly for floating controls (never modal cards)
  static Color get glassSurface => switch (_mode) {
        AppThemeMode.cosmicLight =>
          const Color(0xFFFFFFFF).withValues(alpha: 0.78),
        AppThemeMode.dusk => const Color(0xFF1D2230).withValues(alpha: 0.76),
        AppThemeMode.closewise =>
          const Color(0xFF1C2030).withValues(alpha: 0.74),
      };
  static Color get glassBorder => switch (_mode) {
        AppThemeMode.cosmicLight =>
          const Color(0xFFFFFFFF).withValues(alpha: 0.88),
        AppThemeMode.dusk => const Color(0xFFFFFFFF).withValues(alpha: 0.14),
        AppThemeMode.closewise =>
          const Color(0xFFFFFFFF).withValues(alpha: 0.14),
      };
  static Color get glassOuterBorder => switch (_mode) {
        AppThemeMode.cosmicLight =>
          const Color(0xFFD1D5DB).withValues(alpha: 0.75),
        AppThemeMode.dusk => const Color(0xFF363E52).withValues(alpha: 0.75),
        AppThemeMode.closewise =>
          const Color(0xFF3A4059).withValues(alpha: 0.78),
      };

  // Concentric 8-point radii
  static const double bsRadius = 12.0;
  static const double bsRadiusLg = 16.0;
  static const double bsRadiusXl = 24.0;

  // Step 6: No drop shadows — crisp hairline borders & surface contrast
  static List<BoxShadow> get bsShadowSm => const [];
  static List<BoxShadow> get bsShadowHero => const [];

  static ThemeData get highContrastTheme => themeFor(_mode);

  static ThemeData get cosmicLightTheme =>
      _buildTheme(targetMode: AppThemeMode.cosmicLight);
  static ThemeData get duskTheme => _buildTheme(targetMode: AppThemeMode.dusk);
  static ThemeData get closewiseTheme =>
      _buildTheme(targetMode: AppThemeMode.closewise);

  static ThemeData themeFor(AppThemeMode targetMode) {
    return switch (targetMode) {
      AppThemeMode.cosmicLight => cosmicLightTheme,
      AppThemeMode.dusk => duskTheme,
      AppThemeMode.closewise => closewiseTheme,
    };
  }

  static ThemeData _buildTheme({required AppThemeMode targetMode}) {
    final prev = _mode;
    _mode = targetMode;
    final bool isDark = targetMode.isDark;

    final colorScheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: bsAccent,
      onPrimary: inkOnDark,
      secondary: bsAccent,
      onSecondary: bsAccentInk,
      error: bsDanger,
      onError: isDark ? const Color(0xFF141528) : Colors.white,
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
      brightness: isDark ? Brightness.dark : Brightness.light,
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
        secondaryLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: inkOnDark,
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

    _mode = prev;
    return theme;
  }
}
