import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single Source of Truth for Brand & Semantic Tokens.
/// Changing [primary] / [primaryDark] / [primaryLight] / [primaryAccent] here
/// automatically propagates across the entire application via [AppTheme] & Material 3 [ColorScheme].
class AppColors {
  // Primary Brand Palette — Swiss/Editorial Executive Navy & White
  static const Color primaryDark = Color(0xFF0A1B33);          // Deepest Midnight Navy
  static const Color primary = Color(0xFF0F2744);              // Executive Brand Navy
  static const Color primaryLight = Color(0xFFEBF1F8);         // Soft Navy Surface Tint
  static const Color primaryContainerLight = Color(0xFFE3ECF6);// M3 Primary Container (Light)
  static const Color primaryAccent = Color(0xFF93C5FD);        // Adaptive Dark-Mode Ice-Navy Accent
  static const Color primaryContainerDark = Color(0xFF173257); // M3 Primary Container (Dark)

  // Secondary Brand Palette — Slate Navy (cohesive with Primary Navy)
  static const Color secondary = Color(0xFF2B4C7E);            // Slate Navy
  static const Color secondaryLight = Color(0xFFEEF3F9);       // Soft Slate Navy Container

  // Semantic Status Tokens (Restrained Enterprise)
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);
  static const Color error = Color(0xFFB91C1C);
  static const Color info = Color(0xFF1D4ED8);

  // Material 3 Surface & Neutral Tokens (Light — Crisp White & Cool Paper)
  static const Color lightCanvas = Color(0xFFF7F9FC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBentoBg = Color(0xFFFFFFFF);
  static const Color lightBentoBorder = Color(0xFFE4E9F1);
  static const Color lightDivider = Color(0xFFE8EDF5);
  static const Color lightObsidian = Color(0xFF0F172A);
  static const Color lightMuted = Color(0xFF5B6B82);

  // Material 3 Surface & Neutral Tokens (Dark — Deep Midnight Navy)
  static const Color darkCanvas = Color(0xFF09101C);
  static const Color darkCard = Color(0xFF101929);
  static const Color darkBentoBg = Color(0xFF101929);
  static const Color darkBentoBorder = Color(0xFF1F2F47);
  static const Color darkDivider = Color(0xFF1B293F);
  static const Color darkTextPrimary = Color(0xFFF4F7FB);
  static const Color darkMuted = Color(0xFF94A3B8);

  // Attendance Status Colors (Mapped to Semantic Tokens)
  static const Color present = success;
  static const Color presentBg = Color(0xFFDCFCE7);

  static const Color absent = error;
  static const Color absentBg = Color(0xFFFEE2E2);

  static const Color late = warning;
  static const Color lateBg = Color(0xFFFEF3C7);

  static const Color leave = info;
  static const Color leaveBg = Color(0xFFDBEAFE);

  static const Color halfDay = Color(0xFFC2410C);
  static const Color halfDayBg = Color(0xFFFFEDD5);

  static const Color unmarked = Color(0xFF64748B);
  static const Color unmarkedBg = Color(0xFFF1F5F9);

  // Legacy Surface & Neutrals (Mapped to M3 Tokens)
  static const Color bgDark = darkCanvas;
  static const Color bgLight = lightCanvas;
  static const Color surface = lightCard;
  static const Color textPrimary = lightObsidian;
  static const Color textSecondary = lightMuted;
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color border = lightBentoBorder;
  static const Color cardShadow = Color(0x060F172A);
}

/// Reactive Light / Dark Theme Controller persisted in SharedPreferences.
class ThemeController extends GetxController {
  static const _kThemePrefKey = 'app_dark_mode_enabled';
  final RxBool isDark = false.obs;

  ThemeMode get themeMode => isDark.value ? ThemeMode.dark : ThemeMode.light;

  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      isDark.value = prefs.getBool(_kThemePrefKey) ?? false;
      _applySystemUi(isDark.value);
    } catch (_) {}
  }

  Future<void> toggleTheme() async {
    isDark.value = !isDark.value;
    Get.changeThemeMode(themeMode);
    _applySystemUi(isDark.value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kThemePrefKey, isDark.value);
    } catch (_) {}
  }

  void _applySystemUi(bool dark) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
    );
  }
}

/// Material 3 `ThemeExtension` for domain-specific semantic colors (Success, Warning, Info)
/// that adapt automatically between Light and Dark themes.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color info;
  final Color onInfo;
  final Color infoContainer;

  const AppSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
  });

  static const AppSemanticColors light = AppSemanticColors(
    success: AppColors.success,
    onSuccess: Colors.white,
    successContainer: Color(0xFFDCFCE7),
    warning: AppColors.warning,
    onWarning: Color(0xFF1E293B),
    warningContainer: Color(0xFFFEF3C7),
    info: AppColors.info,
    onInfo: Colors.white,
    infoContainer: Color(0xFFDBEAFE),
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: Color(0xFF34D399),
    onSuccess: Color(0xFF064E3B),
    successContainer: Color(0xFF064E3B),
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF451A03),
    warningContainer: Color(0xFF451A03),
    info: Color(0xFF60A5FA),
    onInfo: Color(0xFF1E3A8A),
    infoContainer: Color(0xFF1E3A8A),
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
    );
  }
}

extension ThemeContextExtension on BuildContext {
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}

/// Unified Material 3 Design System & Adaptive Theme Tokens.
/// All screens MUST read colors from `Theme.of(context).colorScheme`, `context.semanticColors`,
/// or `AppTheme.*(context)` rather than hardcoding brand or surface hex values.
class AppTheme {
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static ColorScheme scheme(BuildContext context) => Theme.of(context).colorScheme;

  static AppSemanticColors semantic(BuildContext context) => context.semanticColors;

  static Color canvas(BuildContext context) => Theme.of(context).scaffoldBackgroundColor;

  static Color surface(BuildContext context) => scheme(context).surface;

  static Color bentoBg(BuildContext context) => scheme(context).surface;

  static Color bentoBorder(BuildContext context) => scheme(context).outlineVariant;

  static Color divider(BuildContext context) => scheme(context).outlineVariant;

  static Color headline(BuildContext context) => scheme(context).onSurface;

  static Color muted(BuildContext context) => scheme(context).onSurfaceVariant;

  static Color iconTileBg(BuildContext context) => scheme(context).surfaceContainerHigh;

  /// Primary Brand Color from active Material 3 ColorScheme
  static Color brand(BuildContext context) => scheme(context).primary;

  /// Soft Brand Container Background from active Material 3 ColorScheme
  static Color brandSoftBg(BuildContext context) => scheme(context).primaryContainer;

  /// Foreground text/icon on [brandSoftBg]
  static Color onBrandSoftBg(BuildContext context) => scheme(context).onPrimaryContainer;

  /// Primary Pill CTA Background & Foreground from active Material 3 ColorScheme
  static Color primaryCtaBg(BuildContext context) => scheme(context).primary;

  static Color primaryCtaFg(BuildContext context) => scheme(context).onPrimary;

  static List<Color> brandGradient(BuildContext context) => [
        scheme(context).primary,
        scheme(context).secondary,
      ];

  static SystemUiOverlayStyle overlayStyle(BuildContext context) {
    final dark = isDark(context);
    return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: surface(context),
    );
  }

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      brightness: Brightness.light,
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primaryContainerLight,
      onPrimaryContainer: AppColors.primary,
      secondary: AppColors.secondary,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.secondaryLight,
      onSecondaryContainer: AppColors.primary,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: const Color(0xFFFEE2E2),
      onErrorContainer: const Color(0xFF991B1B),
      surface: AppColors.lightCard,
      onSurface: AppColors.lightObsidian,
      surfaceContainerLowest: AppColors.lightCard,
      surfaceContainerLow: AppColors.lightCanvas,
      surfaceContainer: const Color(0xFFEEF2F6),
      surfaceContainerHigh: AppColors.lightCanvas,
      surfaceContainerHighest: const Color(0xFFE2E8F0),
      onSurfaceVariant: AppColors.lightMuted,
      outline: const Color(0xFFCBD5E1),
      outlineVariant: AppColors.lightBentoBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: AppColors.lightCanvas,
      colorScheme: colorScheme,
      extensions: const [AppSemanticColors.light],
      dividerTheme: const DividerThemeData(
        color: AppColors.lightDivider,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        backgroundColor: AppColors.lightCanvas,
        foregroundColor: AppColors.lightObsidian,
        titleTextStyle: TextStyle(
          color: AppColors.lightObsidian,
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 0.8),
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: -0.1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.lightObsidian,
          side: const BorderSide(color: AppColors.lightBentoBorder, width: 1),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppColors.lightMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.lightBentoBorder;
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightCanvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.lightBentoBorder, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: AppColors.secondary,
      primary: AppColors.primaryAccent,
      onPrimary: AppColors.primaryDark,
      primaryContainer: AppColors.primaryContainerDark,
      onPrimaryContainer: const Color(0xFFE0ECFF),
      secondary: AppColors.secondary,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFF172947),
      onSecondaryContainer: const Color(0xFFD6E4FA),
      error: const Color(0xFFF87171),
      onError: const Color(0xFF450A0A),
      errorContainer: const Color(0xFF450A0A),
      onErrorContainer: const Color(0xFFFCA5A5),
      surface: AppColors.darkCard,
      onSurface: AppColors.darkTextPrimary,
      surfaceContainerLowest: AppColors.darkCanvas,
      surfaceContainerLow: AppColors.darkCard,
      surfaceContainer: const Color(0xFF152236),
      surfaceContainerHigh: const Color(0xFF1A2940),
      surfaceContainerHighest: const Color(0xFF223450),
      onSurfaceVariant: AppColors.darkMuted,
      outline: const Color(0xFF334155),
      outlineVariant: AppColors.darkBentoBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: AppColors.darkCanvas,
      colorScheme: colorScheme,
      extensions: const [AppSemanticColors.dark],
      dividerTheme: const DividerThemeData(
        color: AppColors.darkDivider,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        backgroundColor: AppColors.darkCanvas,
        foregroundColor: AppColors.darkTextPrimary,
        titleTextStyle: TextStyle(
          color: AppColors.darkTextPrimary,
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1C2638),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: Color(0xFF2E3C54), width: 0.8),
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF8FAFC),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: -0.1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primaryAccent,
          foregroundColor: AppColors.primaryDark,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkTextPrimary,
          side: const BorderSide(color: AppColors.darkBentoBorder, width: 1),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primaryDark;
          return AppColors.darkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primaryAccent;
          return AppColors.darkBentoBorder;
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkCanvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkBentoBorder, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primaryAccent, width: 1.5),
        ),
      ),
    );
  }
}
