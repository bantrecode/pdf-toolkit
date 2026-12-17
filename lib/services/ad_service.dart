import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/constants/ad_ids.dart';
import 'connectivity_service.dart';

/// Kết quả một lần mời xem quảng cáo.
enum AdShowResult {
  /// Người dùng xem đủ và được thưởng -> được phép mở khóa.
  rewarded,

  /// Người dùng đóng quảng cáo trước khi nhận thưởng.
  dismissedWithoutReward,

  /// Không có mạng.
  noInternet,

  /// Quảng cáo chưa tải xong / không có quảng cáo để hiển thị.
  notAvailable,

  /// Lỗi khi hiển thị.
  failed,
}

/// Quản lý Rewarded Ad: preload, hiển thị, tải lại sau khi xem.
/// Không ghi trạng thái mở khóa (việc của UnlockManagerService).
class AdService {
  AdService(this._connectivity);

  final ConnectivityService _connectivity;

  RewardedAd? _rewardedAd;
  bool _isLoading = false;
  bool _initialized = false;
  int _loadAttempts = 0;
  Timer? _retryTimer;

  static const int _maxRetries = 4;

  bool get isAdReady => _rewardedAd != null;

  /// Gọi 1 lần khi mở app: xin đồng ý (UMP/GDPR), khởi tạo SDK, tải sẵn quảng cáo.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await _requestConsent();
    await MobileAds.instance.initialize();
    unawaited(preloadRewardedAd());
  }

  Future<void> _requestConsent() async {
    final completer = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((formError) {
          if (formError != null) {
            debugPrint('UMP form error: ${formError.message}');
          }
          if (!completer.isCompleted) completer.complete();
        });
      },
      (error) {
        debugPrint('UMP update error: ${error.message}');
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future;
  }

  /// Tải sẵn quảng cáo. An toàn khi gọi nhiều lần.
  Future<void> preloadRewardedAd() async {
    if (_rewardedAd != null || _isLoading) return;
    if (!await _connectivity.hasConnection()) return; // không có mạng: bỏ qua
    if (!await _canRequestAds()) return;

    _isLoading = true;
    await RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isLoading = false;
          _loadAttempts = 0;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded load failed: ${error.message}');
          _rewardedAd = null;
          _isLoading = false;
          _scheduleRetry();
        },
      ),
    );
  }

  Future<bool> _canRequestAds() async {
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return true;
    }
  }

  /// Thử lại với độ trễ tăng dần, tối đa [_maxRetries] lần.
  void _scheduleRetry() {
    if (_loadAttempts >= _maxRetries) return;
    _loadAttempts++;
    _retryTimer?.cancel();
    _retryTimer = Timer(
      Duration(seconds: 2 << _loadAttempts),
      preloadRewardedAd,
    );
  }

  /// Hiển thị quảng cáo. Hoàn tất khi người dùng đóng quảng cáo.
  Future<AdShowResult> showRewardedAd() async {
    if (!await _connectivity.hasConnection()) return AdShowResult.noInternet;

    final ad = _rewardedAd;
    if (ad == null) {
      unawaited(preloadRewardedAd()); // thử tải cho lần sau
      return AdShowResult.notAvailable;
    }
    _rewardedAd = null; // mỗi quảng cáo chỉ dùng 1 lần

    final completer = Completer<AdShowResult>();
    var earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        unawaited(preloadRewardedAd()); // tải lại ngay cho lần sau
        if (!completer.isCompleted) {
          completer.complete(
            earned
                ? AdShowResult.rewarded
                : AdShowResult.dismissedWithoutReward,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded show failed: ${error.message}');
        ad.dispose();
        unawaited(preloadRewardedAd());
        if (!completer.isCompleted) completer.complete(AdShowResult.failed);
      },
    );

    await ad.show(onUserEarnedReward: (_, reward) => earned = true);
    return completer.future;
  }

  void dispose() {
    _retryTimer?.cancel();
    _rewardedAd?.dispose();
    _rewardedAd = null;
  }
}
