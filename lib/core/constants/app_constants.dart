/// Hằng số dùng chung toàn app.
abstract final class AppConstants {
  /// Giai đoạn dùng thử: mở toàn bộ tính năng, không hiện quảng cáo.
  /// Đặt `false` khi bắt đầu giới hạn/nâng cấp tính năng (luồng credit + quảng
  /// cáo ở unlock_controller.dart vẫn còn nguyên).
  static const bool fullAccessTrial = true;

  /// Số lượt dùng thử Pro miễn phí khi cài app lần đầu.
  static const int initialFreeCredits = 2;

  /// Thời hạn mở khóa sau khi xem xong quảng cáo.
  static const Duration unlockDuration = Duration(hours: 24);

  /// Sai số cho phép khi so sánh đồng hồ máy (tránh báo nhầm đồng hồ bị lùi).
  static const Duration clockTolerance = Duration(minutes: 5);

  /// Nơi đặt file cấu hình từ xa (chỉ HTTPS).
  static const String remoteConfigUrl =
      'https://raw.githubusercontent.com/bantrecode/pdf-toolkit/main/remote_config.json';
}

/// Khóa lưu trong SharedPreferences.
abstract final class PrefsKeys {
  static const String freeCredits = 'free_pro_credits';
  static const String unlockExpiryMs = 'unlock_expiry_timestamp';
  static const String offlineGraceMonth = 'offline_grace_month'; // yyyy-MM
  static const String lastSeenMs = 'last_seen_timestamp';
  static const String remoteConfigJson = 'remote_config_json';
  static const String remoteConfigFetchedMs = 'remote_config_fetched_ms';
  static const String dismissedMaintenance = 'dismissed_maintenance';
  static const String updateLastCheckMs = 'update_last_check_ms';
  static const String updateSkipVersion = 'update_skip_version';
  static const String updateSkipUntilMs = 'update_skip_until_ms';
}
