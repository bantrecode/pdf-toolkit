import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import 'features/home/presentation/home_screen.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/platform_support.dart';
import 'providers/providers.dart';
import 'services/secure_cleanup_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  final storage = await StorageService.create();
  // Bảo mật chạy ngầm: dọn file tạm (ảnh quét dở, bản sao PDF) của lần chạy trước.
  unawaited(SecureCleanupService().wipeTemp());

  final container = ProviderContainer(
    overrides: [storageServiceProvider.overrideWithValue(storage)],
  );
  // Không chặn việc hiển thị UI: xin đồng ý + khởi tạo quảng cáo chạy nền.
  if (PlatformSupport.supportsAds && !AppConstants.fullAccessTrial) {
    unawaited(container.read(adServiceProvider).initialize());
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        title: 'PDF Toolkit',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const HomeScreen(),
      ),
    ),
  );
}
