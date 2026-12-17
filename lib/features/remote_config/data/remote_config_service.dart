import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../../../services/storage_service.dart';
import 'remote_config.dart';

/// Tải + lưu cache cấu hình từ xa (offline-first, không bao giờ ném lỗi).
class RemoteConfigService {
  RemoteConfigService(
    this._storage, {
    Dio? dio,
    this._url = AppConstants.remoteConfigUrl,
    DateTime Function()? clock,
  }) : _dio = dio ?? Dio(),
       _clock = clock ?? DateTime.now;

  final StorageService _storage;
  final Dio _dio;
  final String _url;
  final DateTime Function() _clock;

  static const Duration timeout = Duration(seconds: 4);
  static const Duration minInterval = Duration(hours: 1);

  /// Đọc cache (đồng bộ). Không có/hỏng thì trả mặc định.
  RemoteConfig loadCached() {
    final raw = _storage.getString(PrefsKeys.remoteConfigJson);
    if (raw == null) return RemoteConfig.defaults;
    try {
      return RemoteConfig.fromJson(jsonDecode(raw));
    } catch (_) {
      return RemoteConfig.defaults;
    }
  }

  /// Tải bản mới. Trả `null` nếu bỏ qua/thất bại (khi đó giữ nguyên cache).
  Future<RemoteConfig?> refresh({bool force = false}) async {
    if (Uri.tryParse(_url)?.scheme != 'https') return null;
    if (!force) {
      final last = _storage.getInt(PrefsKeys.remoteConfigFetchedMs);
      if (last != null &&
          _clock().difference(DateTime.fromMillisecondsSinceEpoch(last)) <
              minInterval) {
        return null;
      }
    }
    try {
      final res = await _dio.get<String>(
        _url,
        options: Options(
          responseType: ResponseType.plain,
          sendTimeout: timeout,
          receiveTimeout: timeout,
        ),
      );
      final body = res.data;
      if (body == null) return null;
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null; // không phải JSON object: giữ cache cũ
      await _storage.setString(PrefsKeys.remoteConfigJson, body);
      await _storage.setInt(
        PrefsKeys.remoteConfigFetchedMs,
        _clock().millisecondsSinceEpoch,
      );
      return RemoteConfig.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}
