import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../remote_config/application/remote_config_provider.dart';
import '../presentation/tools_catalog.dart';
import 'tools_config.dart';

/// Toàn bộ công cụ (tab Công cụ) sau khi áp cấu hình từ xa.
final allToolsProvider = Provider<List<ToolEntry>>(
  (ref) => resolveTools(allTools, ref.watch(remoteConfigProvider).tools),
);

/// Công cụ nhanh (Trang chủ).
final quickToolsProvider = Provider<List<ToolEntry>>(
  (ref) => resolveQuickTools(ref.watch(remoteConfigProvider).tools),
);
