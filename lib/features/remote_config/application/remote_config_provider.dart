import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../providers/providers.dart';
import '../data/remote_config.dart';
import '../data/remote_config_service.dart';

final remoteConfigServiceProvider = Provider<RemoteConfigService>(
  (ref) => RemoteConfigService(ref.watch(storageServiceProvider)),
);

/// Cấu hình hiện hành: cache đọc đồng bộ ngay, rồi tải ngầm bản mới.
class RemoteConfigNotifier extends Notifier<RemoteConfig> {
  @override
  RemoteConfig build() {
    final service = ref.read(remoteConfigServiceProvider);
    final cached = service.loadCached();
    if (ref.read(remoteConfigAutoRefreshProvider)) {
      unawaited(refresh());
    }
    return cached;
  }

  /// [force] bỏ qua giới hạn 1 giờ (kéo để làm mới).
  Future<void> refresh({bool force = false}) async {
    final fresh = await ref
        .read(remoteConfigServiceProvider)
        .refresh(force: force);
    if (fresh != null && ref.mounted) state = fresh;
  }
}

final remoteConfigProvider =
    NotifierProvider<RemoteConfigNotifier, RemoteConfig>(
      RemoteConfigNotifier.new,
    );

/// Tắt trong test để không gọi mạng.
final remoteConfigAutoRefreshProvider = Provider<bool>((ref) => true);

/// Chế độ dùng thử/mở toàn bộ: cờ từ xa `enable_ads` ghi đè hằng số.
final fullAccessProvider = Provider<bool>((ref) {
  final ads = ref.watch(remoteConfigProvider).enableAds;
  return ads == null ? AppConstants.fullAccessTrial : !ads;
});
