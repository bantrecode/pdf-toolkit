/// Tông màu lễ hội chọn từ xa. Chỉ nhận các preset có sẵn trong app.
enum ThemePreset {
  standard('default'),
  tet('tet'),
  christmas('christmas');

  const ThemePreset(this.key);
  final String key;

  static ThemePreset parse(Object? v) {
    for (final p in values) {
      if (p.key == v) return p;
    }
    return standard;
  }
}

/// Cấu hình từ xa (bất biến). Mọi trường đều có giá trị mặc định an toàn;
/// dữ liệu sai kiểu/thiếu chỉ làm trường đó rơi về mặc định.
class RemoteConfig {
  const RemoteConfig({
    this.schemaVersion = 1,
    this.themePreset = ThemePreset.standard,
    this.splashBannerUrl = '',
    this.homeBannerUrl = '',
    this.homeBannerLink = '',
    this.trialDurationHours = defaultTrialHours,
    this.enableAds,
    this.maintenanceMessage = '',
    this.maintenanceBlocking = false,
    this.tools = const [],
    this.appUpdate = const {},
  });

  /// Phiên bản schema mà app này hiểu.
  static const int supportedSchema = 1;
  static const int defaultTrialHours = 24;
  static const RemoteConfig defaults = RemoteConfig();

  final int schemaVersion;
  final ThemePreset themePreset;
  final String splashBannerUrl;
  final String homeBannerUrl;
  final String homeBannerLink;
  final int trialDurationHours;

  /// `null` = không ghi đè, dùng `AppConstants.fullAccessTrial`.
  final bool? enableAds;
  final String maintenanceMessage;
  final bool maintenanceBlocking;

  /// Danh sách thô cho Server-Driven UI (xem `ToolItemConfig`).
  final List<Map<String, dynamic>> tools;

  /// Khoá `app_update` thô (xem `UpdateInfo`).
  final Map<String, dynamic> appUpdate;

  Duration get unlockDuration => Duration(hours: trialDurationHours);
  bool get hasMaintenance => maintenanceMessage.trim().isNotEmpty;

  /// Chỉ chấp nhận URL HTTPS hợp lệ, còn lại trả chuỗi rỗng.
  static String safeHttpsUrl(Object? v) {
    if (v is! String) return '';
    final u = Uri.tryParse(v.trim());
    if (u == null || u.scheme != 'https' || u.host.isEmpty) return '';
    return u.toString();
  }

  factory RemoteConfig.fromJson(Object? json) {
    if (json is! Map) return defaults;
    final m = Map<String, dynamic>.from(json);
    final schema = m['schema_version'] is int ? m['schema_version'] as int : 1;

    final hours = m['trial_duration_hours'];
    final tools = m['tools'];
    final update = m['app_update'];
    return RemoteConfig(
      schemaVersion: schema,
      themePreset: ThemePreset.parse(m['theme_preset']),
      splashBannerUrl: safeHttpsUrl(m['splash_banner_url']),
      homeBannerUrl: safeHttpsUrl(m['home_banner_url']),
      homeBannerLink: safeHttpsUrl(m['home_banner_link']),
      trialDurationHours: hours is num
          ? hours.toInt().clamp(1, 168)
          : defaultTrialHours,
      enableAds: m['enable_ads'] is bool ? m['enable_ads'] as bool : null,
      maintenanceMessage: m['maintenance_message'] is String
          ? (m['maintenance_message'] as String).trim()
          : '',
      maintenanceBlocking: m['maintenance_blocking'] == true,
      tools: tools is List
          ? [
              for (final t in tools)
                if (t is Map) Map<String, dynamic>.from(t),
            ]
          : const [],
      appUpdate: update is Map ? Map<String, dynamic>.from(update) : const {},
    );
  }
}
