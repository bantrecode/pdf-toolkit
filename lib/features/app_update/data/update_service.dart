import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../../../services/storage_service.dart';
import 'update_info.dart';

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Kiểm tra, tải và xác minh bản cập nhật. Không phụ thuộc UI.
class UpdateService {
  UpdateService(
    this._storage, {
    Dio? dio,
    DateTime Function()? clock,
    Future<Directory> Function()? tempDir,
  }) : _dio = dio ?? Dio(),
       _clock = clock ?? DateTime.now,
       _tempDir = tempDir ?? _defaultTemp;

  final StorageService _storage;
  final Dio _dio;
  final DateTime Function() _clock;
  final Future<Directory> Function() _tempDir;

  static const String repoUrl = 'https://github.com/bantrecode/pdf-toolkit';
  static const String _api =
      'https://api.github.com/repos/bantrecode/pdf-toolkit/releases/latest';
  static const Duration checkInterval = Duration(hours: 12);
  static const Duration skipFor = Duration(days: 3);
  static const Duration timeout = Duration(seconds: 5);

  static Future<Directory> _defaultTemp() async =>
      Directory.systemTemp.createTemp('pdf_toolkit_');

  /// Có nên tự kiểm tra lúc mở app (mỗi 12 giờ).
  bool get dueForAutoCheck {
    final last = _storage.getInt(PrefsKeys.updateLastCheckMs);
    return last == null ||
        _clock().difference(DateTime.fromMillisecondsSinceEpoch(last)) >=
            checkInterval;
  }

  /// "Để sau": không nhắc lại [version] trong 3 ngày.
  Future<void> skip(String version) async {
    await _storage.setString(PrefsKeys.updateSkipVersion, version);
    await _storage.setInt(
      PrefsKeys.updateSkipUntilMs,
      _clock().add(skipFor).millisecondsSinceEpoch,
    );
  }

  bool isSkipped(String version) {
    if (_storage.getString(PrefsKeys.updateSkipVersion) != version) {
      return false;
    }
    final until = _storage.getInt(PrefsKeys.updateSkipUntilMs) ?? 0;
    return _clock().millisecondsSinceEpoch < until;
  }

  /// Trả `null` nếu không có bản mới / tắt / lỗi mạng (không ném lỗi).
  Future<UpdateInfo?> check({
    required String currentVersion,
    required Map<String, dynamic> configUpdate,
    required List<String> abis,
  }) async {
    if (configUpdate['enabled'] == false) return null;
    await _storage.setInt(
      PrefsKeys.updateLastCheckMs,
      _clock().millisecondsSinceEpoch,
    );
    try {
      final latest =
          LatestRelease.fromConfig(configUpdate) ?? await _fetchGithub();
      if (latest == null) return null;
      return evaluateUpdate(
        current: currentVersion,
        latest: latest,
        abis: abis,
        repoUrl: repoUrl,
      );
    } catch (_) {
      return null;
    }
  }

  Future<LatestRelease?> _fetchGithub() async {
    final res = await _dio.get<Object>(
      _api,
      options: Options(
        headers: {'Accept': 'application/vnd.github+json'},
        sendTimeout: timeout,
        receiveTimeout: timeout,
      ),
    );
    return LatestRelease.fromGithub(res.data);
  }

  /// Xoá APK cũ còn sót lại.
  Future<void> cleanup() async {
    try {
      final dir = await _updateDir();
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<Directory> _updateDir() async {
    final base = await _tempDir();
    return Directory('${base.path}${Platform.pathSeparator}updates');
  }

  /// Tải APK, kiểm tra SHA-256 rồi trả về file. Ném [UpdateException] nếu lỗi.
  Future<File> downloadAndVerify(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final apkUrl = info.apkUrl;
    final sumUrl = info.checksumUrl;
    if (apkUrl == null || sumUrl == null) {
      throw const UpdateException('Không tìm thấy bản cài phù hợp.');
    }
    if (!isAllowedDownloadHost(apkUrl) || !isAllowedDownloadHost(sumUrl)) {
      throw const UpdateException('Nguồn tải không được tin cậy.');
    }
    final fileName = Uri.parse(apkUrl).pathSegments.last;
    final dir = await _updateDir();
    await dir.create(recursive: true);
    final part = File('${dir.path}${Platform.pathSeparator}$fileName.part');
    final target = File('${dir.path}${Platform.pathSeparator}$fileName');
    try {
      final sums = await _dio.get<String>(
        sumUrl,
        options: Options(
          responseType: ResponseType.plain,
          receiveTimeout: timeout,
        ),
        cancelToken: cancelToken,
      );
      final expected = parseChecksum(sums.data ?? '', fileName);
      if (expected == null) {
        throw const UpdateException('Thiếu mã kiểm tra toàn vẹn của bản cài.');
      }
      await _dio.download(
        apkUrl,
        part.path,
        cancelToken: cancelToken,
        onReceiveProgress: (r, t) {
          if (t > 0) onProgress?.call((r / t).clamp(0.0, 1.0));
        },
      );
      final actual = (await sha256.bind(part.openRead()).first).toString();
      if (actual != expected) {
        await part.delete();
        throw const UpdateException(
          'File tải về không toàn vẹn (sai mã SHA-256), đã huỷ cài đặt.',
        );
      }
      if (await target.exists()) await target.delete();
      return await part.rename(target.path);
    } on DioException catch (e) {
      if (await part.exists()) await part.delete();
      if (CancelToken.isCancel(e)) {
        throw const UpdateException('Đã huỷ tải.');
      }
      throw const UpdateException(
        'Tải thất bại, hãy kiểm tra mạng và thử lại.',
      );
    } on FileSystemException {
      throw const UpdateException(
        'Không đủ dung lượng hoặc không ghi được file.',
      );
    }
  }
}
