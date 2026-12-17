import '../core/constants/app_constants.dart';
import 'storage_service.dart';

/// Quản lý quyền dùng tính năng Pro.
///
/// Thứ tự ưu tiên: còn hạn mở khóa 24h -> còn lượt miễn phí -> Offline Grace.
/// Không biết gì về quảng cáo hay UI.
class UnlockManagerService {
  UnlockManagerService(
    this._storage, {
    DateTime Function()? clock,
    Duration Function()? unlockDuration,
  }) : _clock = clock ?? DateTime.now,
       _unlockDuration = unlockDuration ?? (() => AppConstants.unlockDuration) {
    // Người dùng mới: tặng sẵn lượt dùng thử.
    if (!_storage.containsKey(PrefsKeys.freeCredits)) {
      _storage.setInt(PrefsKeys.freeCredits, AppConstants.initialFreeCredits);
    }
  }

  final StorageService _storage;
  final DateTime Function() _clock;
  final Duration Function() _unlockDuration;

  /// Thời gian "hiệu lực" = max(giờ máy, mốc lớn nhất từng thấy).
  /// Nếu người dùng chỉnh đồng hồ lùi để kéo dài 24h thì không có tác dụng.
  DateTime get _now {
    final real = _clock();
    final lastSeenMs = _storage.getInt(PrefsKeys.lastSeenMs);
    if (lastSeenMs == null) return real;
    final lastSeen = DateTime.fromMillisecondsSinceEpoch(lastSeenMs);
    return real.isAfter(lastSeen) ? real : lastSeen;
  }

  Future<void> _touchLastSeen() async {
    final nowMs = _now.millisecondsSinceEpoch;
    final lastSeenMs = _storage.getInt(PrefsKeys.lastSeenMs) ?? 0;
    if (nowMs > lastSeenMs) await _storage.setInt(PrefsKeys.lastSeenMs, nowMs);
  }

  // ---- Trạng thái (chỉ đọc) ----

  int get freeCredits => _storage.getInt(PrefsKeys.freeCredits) ?? 0;

  /// Thời điểm hết hạn mở khóa 24h, `null` nếu chưa từng mở khóa.
  DateTime? get unlockExpiry {
    final ms = _storage.getInt(PrefsKeys.unlockExpiryMs);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool get isUnlocked {
    final expiry = unlockExpiry;
    return expiry != null && _now.isBefore(expiry);
  }

  /// Còn lượt Offline Grace trong tháng hiện tại không.
  bool get canUseOfflineGrace =>
      _storage.getString(PrefsKeys.offlineGraceMonth) != _monthKey(_now);

  /// Được dùng tính năng Pro mà không cần xem quảng cáo / tiêu lượt?
  /// (đang trong thời hạn mở khóa 24h)
  bool canAccessFeature() => isUnlocked;

  /// Có thể dùng ngay (mở khóa 24h hoặc còn lượt miễn phí)?
  bool get hasFreeAccess => isUnlocked || freeCredits > 0;

  // ---- Hành động ----

  /// Trừ 1 lượt miễn phí. Trả về `false` nếu đã hết lượt.
  Future<bool> consumeFreeCredit() async {
    final credits = freeCredits;
    if (credits <= 0) return false;
    await _storage.setInt(PrefsKeys.freeCredits, credits - 1);
    await _touchLastSeen();
    return true;
  }

  /// Mở khóa 24 giờ kể từ bây giờ (gọi sau khi người dùng xem xong quảng cáo).
  Future<void> unlockFor24Hours() async {
    final expiry = _now.add(_unlockDuration());
    await _storage.setInt(
      PrefsKeys.unlockExpiryMs,
      expiry.millisecondsSinceEpoch,
    );
    await _touchLastSeen();
  }

  /// Dùng lượt "Cứu nguy Offline" (1 lần/tháng). Trả về `false` nếu đã dùng
  /// trong tháng này. Tự reset sang tháng mới.
  Future<bool> useOfflineGrace() async {
    if (!canUseOfflineGrace) return false;
    await _storage.setString(PrefsKeys.offlineGraceMonth, _monthKey(_now));
    await _touchLastSeen();
    return true;
  }

  static String _monthKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}';
}
