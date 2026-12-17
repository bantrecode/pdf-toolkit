import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/app_primary_button.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/result_bar.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/merge_pdf_controller.dart';

/// Chỉ hiển thị và bắt sự kiện; logic nằm ở MergePdfController.
class MergePdfScreen extends ConsumerWidget {
  const MergePdfScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mergePdfControllerProvider);
    final controller = ref.read(mergePdfControllerProvider.notifier);
    final merging = state.status == MergeStatus.merging;

    return Scaffold(
      appBar: AppBar(title: const Text('Ghép PDF')),
      body: Column(
        children: [
          Expanded(
            child: state.files.isEmpty
                ? EmptyStateWidget(
                    icon: LucideIcons.combine,
                    title: 'Chọn ít nhất 2 file PDF',
                    message: 'Sắp xếp thứ tự rồi ghép thành một file.',
                    actionLabel: 'Chọn file',
                    onAction: merging ? null : controller.pickFiles,
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: state.files.length,
                    onReorderItem: merging ? (_, _) {} : controller.reorder,
                    itemBuilder: (context, i) {
                      final f = state.files[i];
                      return ListTile(
                        key: ValueKey(f.path),
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(FileUtils.formatSize(f.size)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: 'Bỏ file',
                              onPressed: merging
                                  ? null
                                  : () => controller.removeAt(i),
                            ),
                            ReorderableDragStartListener(
                              index: i,
                              child: const Icon(Icons.drag_handle),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (state.status == MergeStatus.success && state.outputPath != null)
            ResultBar(path: state.outputPath!, title: 'Ghép thành công'),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: merging ? null : controller.pickFiles,
                  icon: const Icon(Icons.add),
                  label: const Text('Chọn file'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppPrimaryButton(
                    label: 'Ghép PDF',
                    loading: merging,
                    onPressed: state.canMerge
                        ? () => controller.merge(
                            requestUnlock: () => showUnlockDialog(context),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
