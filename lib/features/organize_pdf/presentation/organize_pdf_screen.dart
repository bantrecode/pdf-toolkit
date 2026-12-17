import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/result_bar.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/organize_pdf_controller.dart';

/// Sắp xếp trang PDF: kéo để đổi thứ tự, xoay, xoá. Giữ nguyên chữ.
class OrganizePdfScreen extends ConsumerWidget {
  const OrganizePdfScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(organizePdfControllerProvider);
    final c = ref.read(organizePdfControllerProvider.notifier);
    final doc = state.document;

    return Scaffold(
      appBar: AppBar(title: const Text('Sắp xếp trang PDF')),
      body: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.picture_as_pdf),
            title: Text(
              state.file?.name ?? 'Chưa chọn file',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: state.file == null
                ? null
                : Text(
                    '${state.pages.length} trang · '
                    '${FileUtils.formatSize(state.file!.size)}',
                  ),
            trailing: OutlinedButton(
              onPressed: state.busy ? null : c.pickFile,
              child: Text(state.file == null ? 'Chọn file' : 'Đổi file'),
            ),
          ),
          if (doc != null)
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: state.pages.length,
                onReorderItem: state.busy ? (_, _) {} : c.reorder,
                itemBuilder: (context, i) {
                  final edit = state.pages[i];
                  return Card(
                    key: ValueKey(edit.source),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          height: 96,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: RotatedBox(
                              quarterTurns: edit.quarterTurns,
                              child: PdfPageView(
                                document: doc,
                                pageNumber: edit.source + 1,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Vị trí ${i + 1}  (trang gốc ${edit.source + 1})',
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.rotate_right),
                          tooltip: 'Xoay',
                          onPressed: state.busy ? null : () => c.rotate(i),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Xoá trang',
                          onPressed: state.busy || state.pages.length <= 1
                              ? null
                              : () => c.remove(i),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            const Expanded(
              child: Center(child: Text('Chọn một file PDF để bắt đầu')),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (state.status == OrganizeStatus.success &&
              state.outputPath != null)
            ResultBar(path: state.outputPath!, title: 'Đã lưu PDF mới'),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: doc != null && !state.busy
                    ? () =>
                          c.save(requestUnlock: () => showUnlockDialog(context))
                    : null,
                child: state.status == OrganizeStatus.saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Lưu PDF'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
