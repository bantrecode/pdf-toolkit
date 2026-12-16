import 'dart:io' show Platform;

/// Khả năng theo nền tảng. App chạy trên Android, iOS, Windows và macOS.
abstract final class PlatformSupport {
  static bool get isMobile => Platform.isAndroid || Platform.isIOS;
  static bool get isDesktop => Platform.isWindows || Platform.isMacOS;

  /// Quảng cáo AdMob chỉ có trên di động (SDK không hỗ trợ desktop).
  static bool get supportsAds => isMobile;

  /// Chụp ảnh bằng camera và màn hình cắt ảnh native chỉ có trên di động.
  static bool get supportsCameraAndCrop => isMobile;
}
