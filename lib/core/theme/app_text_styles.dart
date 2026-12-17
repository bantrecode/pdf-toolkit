import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Phân cấp chữ. Màu được gán qua [textTheme] theo từng chế độ sáng/tối.
abstract final class AppTextStyles {
  static const double _lineTight = 1.25;

  static TextTheme textTheme({
    required Color primary,
    required Color secondary,
  }) => TextTheme(
    headlineLarge: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w800,
      height: _lineTight,
      letterSpacing: -0.5,
      color: primary,
    ),
    headlineMedium: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: _lineTight,
      letterSpacing: -0.3,
      color: primary,
    ),
    titleLarge: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: primary,
    ),
    titleMedium: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: primary,
    ),
    titleSmall: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: primary,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: primary),
    bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: primary),
    bodySmall: TextStyle(fontSize: 12.5, height: 1.35, color: secondary),
    labelLarge: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: primary,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: secondary,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: secondary,
    ),
  );

  static TextTheme get light => textTheme(
    primary: AppColors.textPrimary,
    secondary: AppColors.textSecondary,
  );

  static TextTheme get studio => textTheme(
    primary: AppColors.studioText,
    secondary: AppColors.studioTextMuted,
  );
}
