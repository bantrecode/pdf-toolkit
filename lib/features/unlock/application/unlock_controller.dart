import '../../../core/constants/app_constants.dart';
import '../../../core/utils/platform_support.dart';
import '../../../services/ad_service.dart';
import '../../../services/connectivity_service.dart';
import '../../../services/unlock_manager_service.dart';

/// Kết quả kiểm tra quyền trước khi chạy một tính năng Pro.
enum AccessDecision {
  /// Đang trong 24h mở khóa.
  unlocked,

  /// Dùng 1 lượt miễn phí (chỉ trừ sau khi tính năng chạy thành công).
  freeCredit,

  /// Không có mạng: dùng lượt Cứu nguy Offline của tháng này.
  offlineGrace,

  /// Phải xem quảng cáo để mở khóa 24h.
  needsAd,

  /// Không có mạng và đã dùng hết lượt Cứu nguy Offline.
  needsInternet,
}

/// Điều phối: kiểm quyền -> lượt miễn phí / offline grace / xem quảng cáo.
/// Không dựng widget.
class UnlockController {
  UnlockController(
    this._unlock,
    this._ads,
    this._connectivity, {
    bool Function()? fullAccess,
  }) : _fullAccess = fullAccess ?? (() => AppConstants.fullAccessTrial);

  final bool Function() _fullAccess;

  final UnlockManagerService _unlock;
  final AdService _ads;
  final ConnectivityService _connectivity;

  Future<AccessDecision> checkAccess() async {
    if (_fullAccess()) return AccessDecision.unlocked;
    // Desktop (Windows/macOS) không có quảng cáo: dùng tự do.
    if (!PlatformSupport.supportsAds) return AccessDecision.unlocked;
    if (_unlock.canAccessFeature()) return AccessDecision.unlocked;
    if (_unlock.freeCredits > 0) return AccessDecision.freeCredit;
    if (!await _connectivity.hasConnection()) {
      return _unlock.canUseOfflineGrace
          ? AccessDecision.offlineGrace
          : AccessDecision.needsInternet;
    }
    return AccessDecision.needsAd;
  }

  /// Gọi SAU KHI tính năng chạy thành công để ghi nhận lượt dùng.
  Future<void> commitUsage(AccessDecision decision) async {
    switch (decision) {
      case AccessDecision.freeCredit:
        await _unlock.consumeFreeCredit();
      case AccessDecision.offlineGrace:
        await _unlock.useOfflineGrace();
      case AccessDecision.unlocked:
      case AccessDecision.needsAd:
      case AccessDecision.needsInternet:
        break;
    }
  }

  /// Hiện quảng cáo; nếu xem đủ thì mở khóa 24h.
  Future<AdShowResult> watchAdToUnlock() async {
    final result = await _ads.showRewardedAd();
    if (result == AdShowResult.rewarded) await _unlock.unlockFor24Hours();
    return result;
  }
}

/// Kết quả cổng kiểm quyền: [decision] != null nghĩa là được chạy tính năng.
typedef GateResult = ({AccessDecision? decision, String? error});

extension UnlockGate on UnlockController {
  /// Luồng chung cho mọi tính năng Pro: kiểm quyền; nếu phải xem quảng cáo thì
  /// nhờ UI hiện hộp thoại qua [requestUnlock].
  Future<GateResult> acquire(Future<bool> Function() requestUnlock) async {
    final decision = await checkAccess();
    if (decision == AccessDecision.needsInternet) {
      return (
        decision: null,
        error:
            'Bạn đã dùng hết lượt miễn phí và lượt offline tháng này. '
            'Vui lòng kết nối mạng để xem quảng cáo mở khóa.',
      );
    }
    if (decision == AccessDecision.needsAd) {
      if (!await requestUnlock()) return (decision: null, error: null);
      return (decision: AccessDecision.unlocked, error: null);
    }
    return (decision: decision, error: null);
  }
}
