import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kReleaseMode;

/// ID quảng cáo.
///
/// Hiện CHỈ dùng Test ID chính thức của Google. Trước khi phát hành, thay
/// các giá trị `_prod*` bằng ad unit ID thật từ tài khoản AdMob.
abstract final class AdIds {
  // Test ID chuẩn của Google cho Rewarded Ad.
  static const String _testRewardedAndroid =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _testRewardedIos =
      'ca-app-pub-3940256099942544/1712485313';

  // TODO(release): điền ID thật từ AdMob.
  static const String _prodRewardedAndroid = '';
  static const String _prodRewardedIos = '';

  static String get rewarded {
    if (!kReleaseMode) {
      return Platform.isAndroid ? _testRewardedAndroid : _testRewardedIos;
    }
    final id = Platform.isAndroid ? _prodRewardedAndroid : _prodRewardedIos;
    assert(id.isNotEmpty, 'Chưa cấu hình Rewarded ad unit ID cho bản release');
    return id.isEmpty
        ? (Platform.isAndroid ? _testRewardedAndroid : _testRewardedIos)
        : id;
  }
}
