import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/recent_files_service.dart';

final recentFilesServiceProvider = Provider<RecentFilesService>(
  (ref) => RecentFilesService(),
);

/// Danh sách tài liệu đã xuất. Gọi `ref.invalidate` để tải lại.
final recentFilesProvider = FutureProvider.autoDispose<List<RecentFile>>(
  (ref) => ref.watch(recentFilesServiceProvider).list(),
);
