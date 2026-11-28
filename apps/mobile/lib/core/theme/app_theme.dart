import 'package:flutter/material.dart';

/// Design tokens — docs/10-design-system.md §1, §3.
/// Nothing in the app hardcodes a hex value outside this file.
abstract final class AppColors {
  // Brand — trust, professionalism, technical stability.
  static const brandPrimary = Color(0xFF2457A7);
  static const brandPrimaryPressed = Color(0xFF1B4485);

  /// Corporate strength: headings, welcome screens, dark sections, brand marks.
  static const navy = Color(0xFF17345F);

  /// Growth and success in hospitality; success metrics and secondary actions.
  static const teal = Color(0xFF16B8A6);

  /// Limited-use attention accent: notifications, unread counters, critical alerts.
  static const brandAccent = Color(0xFFF59E0B);

  // Role accents (derived from the brand triad).
  static const roleFreelancer = brandPrimary;
  static const roleRestaurant = navy;
  static const roleSupplier = teal;

  /// Platform administration — deliberately darker than every partner role.
  static const roleAdmin = brandPrimaryPressed;

  // Status palette.
  static const success = Color(0xFF16A36A);
  static const warning = Color(0xFFE6A23C);
  static const danger = Color(0xFFDC4545);
  static const info = Color(0xFF3985D6);

  // Typography: Arabic-first with a Latin companion of matching x-height.
  static const fontArabic = 'Cairo';
  static const fontLatin = 'Inter';
}

/// Surface/text colours differ per brightness, so they live in a
/// [ThemeExtension] and are read with `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.surface,
    required this.surfaceSunken,
    required this.surfaceField,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.primaryOnSurface,
  });

  /// Cards and sheets (#FFFFFF in light, a lifted navy in dark).
  final Color surface;

  /// Page background.
  final Color surfaceSunken;

  /// Input fields and inset blocks.
  final Color surfaceField;

  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  /// Dates, captions, badges.
  final Color textTertiary;

  /// Brand ink that stays readable on [surface].
  final Color primaryOnSurface;

  static const light = AppPalette(
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF5F7FB),
    surfaceField: Color(0xFFF8FAFC),
    border: Color(0xFFE5EAF2),
    textPrimary: Color(0xFF172033),
    textSecondary: Color(0xFF778196),
    textTertiary: Color(0xFF9AA3B4),
    primaryOnSurface: AppColors.brandPrimary,
  );

  static const dark = AppPalette(
    surface: Color(0xFF16203A),
    surfaceSunken: Color(0xFF0E1626),
    surfaceField: Color(0xFF1C2946),
    border: Color(0xFF27354F),
    textPrimary: Color(0xFFEDF2FB),
    textSecondary: Color(0xFFA3B0C7),
    textTertiary: Color(0xFF7A87A0),
    primaryOnSurface: Color(0xFF7BA7F0),
  );

  @override
  AppPalette copyWith({
    Color? surface,
    Color? surfaceSunken,
    Color? surfaceField,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? primaryOnSurface,
  }) {
    return AppPalette(
      surface: surface ?? this.surface,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      surfaceField: surfaceField ?? this.surfaceField,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      primaryOnSurface: primaryOnSurface ?? this.primaryOnSurface,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      surfaceField: Color.lerp(surfaceField, other.surfaceField, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      primaryOnSurface: Color.lerp(primaryOnSurface, other.primaryOnSurface, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 32.0;
  static const gutter = 16.0;
}

abstract final class AppRadii {
  static const input = 12.0;
  static const card = 16.0;
  static const sheet = 20.0;
}

abstract final class AppTheme {
  /// Arabic screens set Arabic text in Cairo with Inter as the Latin fallback
  /// (and the reverse for English), so mixed copy never looks mismatched.
  static String fontFamilyFor(Locale locale) =>
      locale.languageCode == 'ar' ? AppColors.fontArabic : AppColors.fontLatin;

  static ThemeData light({String fontFamily = AppColors.fontArabic}) =>
      _build(Brightness.light, fontFamily);

  static ThemeData dark({String fontFamily = AppColors.fontArabic}) =>
      _build(Brightness.dark, fontFamily);

  static ThemeData _build(Brightness brightness, String fontFamily) {
    final isLight = brightness == Brightness.light;
    final palette = isLight ? AppPalette.light : AppPalette.dark;
    final fallback = fontFamily == AppColors.fontArabic
        ? const [AppColors.fontLatin]
        : const [AppColors.fontArabic];

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brandPrimary,
      brightness: brightness,
    ).copyWith(
      primary: palette.primaryOnSurface,
      onPrimary: isLight ? Colors.white : const Color(0xFF0B1220),
      secondary: AppColors.teal,
      onSecondary: const Color(0xFF06231F),
      tertiary: AppColors.brandAccent,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      error: AppColors.danger,
    );

    // Arabic needs more line height than Latin; 1.6 is the floor for body text.
    const base = TextTheme(
      displaySmall: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.45),
      headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.45),
      headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.45),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.5),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.7),
      bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, height: 1.7),
      bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, height: 1.6),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3),
      labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1.3, letterSpacing: 0.2),
    );

    // Screen titles and brand marks sit in deep navy in light mode.
    final headingColor = isLight ? AppColors.navy : palette.textPrimary;
    final text = base
        .apply(
          fontFamily: fontFamily,
          fontFamilyFallback: fallback,
          bodyColor: palette.textPrimary,
          displayColor: headingColor,
        )
        .copyWith(
          displaySmall: base.displaySmall?.copyWith(
            color: headingColor,
            fontFamily: fontFamily,
            fontFamilyFallback: fallback,
          ),
          headlineMedium: base.headlineMedium?.copyWith(
            color: headingColor,
            fontFamily: fontFamily,
            fontFamilyFallback: fallback,
          ),
          headlineSmall: base.headlineSmall?.copyWith(
            color: headingColor,
            fontFamily: fontFamily,
            fontFamilyFallback: fallback,
          ),
        );

    final buttonText = text.labelLarge;
    final primaryFill = isLight ? AppColors.brandPrimary : const Color(0xFF2F6BD1);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      scaffoldBackgroundColor: palette.surfaceSunken,
      canvasColor: palette.surface,
      cardColor: palette.surface,
      dividerColor: palette.border,
      textTheme: text,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surfaceSunken,
        surfaceTintColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(color: palette.textPrimary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: primaryFill,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.border,
          disabledForegroundColor: palette.textTertiary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.input)),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: palette.primaryOnSurface,
          side: BorderSide(color: palette.primaryOnSurface),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.input)),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primaryOnSurface,
          textStyle: buttonText,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceField,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        hintStyle: text.bodyMedium?.copyWith(color: palette.textTertiary),
        labelStyle: text.bodyMedium?.copyWith(color: palette.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.primaryOnSurface, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.primaryOnSurface.withAlpha(isLight ? 31 : 56),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.all(
          text.labelSmall?.copyWith(color: palette.textSecondary),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceSunken,
        side: BorderSide(color: palette.border),
        labelStyle: text.bodySmall,
        selectedColor: palette.primaryOnSurface.withAlpha(isLight ? 31 : 56),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? AppColors.navy : palette.surfaceField,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primaryOnSurface,
        linearTrackColor: palette.border,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : palette.textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.primaryOnSurface
              : palette.border,
        ),
      ),
      listTileTheme: ListTileThemeData(textColor: palette.textPrimary, iconColor: palette.textSecondary),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }

  /// Role accent used for avatar rings and hero gradients only (docs/10 §1).
  static Color roleAccent(String accountType) => switch (accountType) {
        'FREELANCER' => AppColors.roleFreelancer,
        'RESTAURANT' => AppColors.roleRestaurant,
        'SUPPLIER' => AppColors.roleSupplier,
        'ADMIN' => AppColors.roleAdmin,
        _ => AppColors.brandPrimary,
      };
}
