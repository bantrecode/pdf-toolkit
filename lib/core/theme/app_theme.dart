import 'package:flutter/material.dart';

import '../../features/remote_config/data/remote_config.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// Theme Material 3. [light] cho giao diện chính, [studio] cho khu vực quét/chỉnh
/// sửa (bọc màn hình bằng `Theme(data: AppTheme.studio, ...)`).
abstract final class AppTheme {
  static const double radiusButton = 14;
  static const double radiusCard = 16;
  static const double radiusSheet = 24;

  static ThemeData get light => forPreset(ThemePreset.standard);

  /// Màu chủ đạo theo preset lễ hội (chọn từ xa).
  static Color primaryOf(ThemePreset p) => switch (p) {
    ThemePreset.standard => AppColors.primary,
    ThemePreset.tet => const Color(0xFFC62828),
    ThemePreset.christmas => const Color(0xFF15803D),
  };

  static ThemeData forPreset(ThemePreset preset) {
    final primary = primaryOf(preset);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: primary,
          surface: AppColors.surface,
          onSurface: AppColors.textPrimary,
          onSurfaceVariant: AppColors.textSecondary,
          outlineVariant: AppColors.border,
          error: AppColors.error,
        );
    return _build(
      scheme,
      AppTextStyles.light,
      scaffold: AppColors.background,
      card: AppColors.surface,
      border: AppColors.border,
      bar: AppColors.background,
      barText: AppColors.textPrimary,
    );
  }

  static ThemeData get studio {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.studioAccent,
          onPrimary: AppColors.studioBackground,
          surface: AppColors.studioBar,
          onSurface: AppColors.studioText,
          onSurfaceVariant: AppColors.studioTextMuted,
          outlineVariant: AppColors.studioBorder,
        );
    return _build(
      scheme,
      AppTextStyles.studio,
      scaffold: AppColors.studioBackground,
      card: AppColors.studioBar,
      border: AppColors.studioBorder,
      bar: AppColors.studioBar,
      barText: AppColors.studioText,
    );
  }

  static ThemeData _build(
    ColorScheme scheme,
    TextTheme text, {
    required Color scaffold,
    required Color card,
    required Color border,
    required Color bar,
    required Color barText,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusButton),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      textTheme: text,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: barText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: shape,
          side: BorderSide(color: border),
          textStyle: text.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusSheet),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      ),
    );
  }
}
