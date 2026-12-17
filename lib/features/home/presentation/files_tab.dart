import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/empty_state_widget.dart';
import '../application/recent_files_provider.dart';
import 'recent_file_tile.dart';

/// Tab "Tài liệu": mọi PDF đã xuất.
class FilesTab extends ConsumerWidget {
  const FilesTab({super.key, required this.onScan});
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(recentFilesProvider);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              'Tài liệu',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          Expanded(
            child: files.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const EmptyStateWidget(
                icon: LucideIcons.triangleAlert,
                title: 'Không đọc được danh sách',
              ),
              data: (list) => list.isEmpty
                  ? EmptyStateWidget(
                      icon: LucideIcons.fileText,
                      title: 'Chưa có tài liệu nào',
                      message: 'Các file PDF bạn xuất sẽ xuất hiện ở đây.',
                      actionLabel: 'Quét tài liệu',
                      onAction: onScan,
                    )
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(recentFilesProvider),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => RecentFileTile(file: list[i]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
