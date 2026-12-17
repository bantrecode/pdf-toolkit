import 'package:flutter/material.dart';

/// Bảng màu của ứng dụng. Light dùng cho Trang chủ / Tài liệu / Cài đặt,
/// Studio (tối) dùng riêng cho khu vực quét và chỉnh sửa.
abstract final class AppColors {
  // ---- Light ----
  static const Color background = Color(0xFFF6F8FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE5E9F0);
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color error = Color(0xFFDC2626);
  static const Color success = Color(0xFF16A34A);

  /// Gradient cho nút / thẻ chính.
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );

  // ---- Pastel cho ô icon công cụ (nền, icon) ----
  static const PastelPair blue = PastelPair(
    Color(0xFFEFF6FF),
    Color(0xFF2563EB),
  );
  static const PastelPair orange = PastelPair(
    Color(0xFFFFF7ED),
    Color(0xFFEA580C),
  );
  static const PastelPair purple = PastelPair(
    Color(0xFFF5F3FF),
    Color(0xFF7C3AED),
  );
  static const PastelPair teal = PastelPair(
    Color(0xFFF0FDFA),
    Color(0xFF0D9488),
  );

  // ---- Dark Studio ----
  static const Color studioBackground = Color(0xFF0B0F19);
  static const Color studioBar = Color(0xFF151C2C);
  static const Color studioText = Color(0xFFF8FAFC);
  static const Color studioTextMuted = Color(0xFF94A3B8);
  static const Color studioBorder = Color(0xFF263148);
  static const Color studioAccent = Color(0xFF60A5FA);
}

/// Cặp màu nền nhạt + màu icon.
class PastelPair {
  const PastelPair(this.background, this.foreground);
  final Color background;
  final Color foreground;
}
