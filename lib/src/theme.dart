import 'package:flutter/material.dart';

const Color kAccent = Color(0xFF1E90FF);
const Color kAccentDark = Color(0xFF1479E8);

/// App colors (dark, modern surface system).
abstract final class AppColors {
  static const Color background = Color(0xFF0A0A0C);
  static const Color surface = Color(0xFF151518);
  static const Color surfaceHigh = Color(0xFF1E1E23);
  static const Color surfaceMid = Color(0xFF24242B);
  static const Color border = Color(0xFF2A2A32);
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFF9B9BA5);
  static const Color textFaint = Color(0xFF5E5E68);

  /// Consistent border radii used across the UI.
  static const BorderRadiusRadius borderRadius = BorderRadiusRadius();
}

class BorderRadiusRadius {
  const BorderRadiusRadius();
  static const double small = 4.0;
  static const double medium = 8.0;
  static const double mediumLarge = 12.0;
  static const double large = 14.0;
  static const double extraLarge = 16.0;
  static const double pill = 21.0;
  static const double appBar = 16.0;
  static const double chip = 20.0;
}

abstract final class AppTheme {
  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: kAccent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: kAccent,
          secondary: kAccent,
          surface: AppColors.surface,
          surfaceContainer: AppColors.surfaceHigh,
          surfaceContainerHigh: AppColors.surfaceMid,
          onSurface: Colors.white,
          onSurfaceVariant: AppColors.textSecondary,
          outline: AppColors.border,
          outlineVariant: AppColors.border,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      splashFactory: InkSparkle.splashFactory,
      textTheme: Typography.material2021(
        platform: TargetPlatform.android,
      ).black.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -0.3,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: kAccent,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceMid,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceHigh,
        selectedColor: kAccent.withValues(alpha: 0.25),
        labelStyle: const TextStyle(color: Colors.white, fontSize: 13),
        secondaryLabelStyle: const TextStyle(
          color: kAccent,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceMid,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerColor: AppColors.border,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceHigh,
        modalBackgroundColor: AppColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
        activeTrackColor: kAccent,
        inactiveTrackColor: Color(0xFF2E2E36),
        thumbColor: Colors.white,
      ),
    );
  }
}
