import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../../providers/providers.dart';
import '../../remote_config/application/remote_config_provider.dart';
import '../data/update_info.dart';
import '../data/update_service.dart';

final updateServiceProvider = Provider<UpdateService>(
  (ref) => UpdateService(
    ref.watch(storageServiceProvider),
    tempDir: getTemporaryDirectory,
  ),
);

/// Kiểm tra bản mới. [manual] = người dùng bấm nút (bỏ qua giới hạn 12h/"Để sau").
Future<UpdateInfo?> checkForUpdate(WidgetRef ref, {bool manual = false}) async {
  try {
    return await _check(ref, manual);
  } catch (_) {
    return null; // plugin thiếu / lỗi bất ngờ: không làm phiền người dùng
  }
}

Future<UpdateInfo?> _check(WidgetRef ref, bool manual) async {
  final service = ref.read(updateServiceProvider);
  if (!manual && !service.dueForAutoCheck) return null;
  final pkg = await PackageInfo.fromPlatform();
  final abis = Platform.isAndroid
      ? (await DeviceInfoPlugin().androidInfo).supportedAbis
      : <String>[];
  final cfg = ref.read(remoteConfigProvider).appUpdate;
  final info = await service.check(
    currentVersion: '${pkg.version}+${pkg.buildNumber}',
    configUpdate: cfg,
    abis: abis,
  );
  if (info == null) return null;
  if (!manual && !info.required && service.isSkipped(info.version)) {
    return null;
  }
  return info;
}
