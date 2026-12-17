import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/result_bar.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/split_pdf_controller.dart';

class SplitPdfScreen extends ConsumerStatefulWidget {
  const SplitPdfScreen({super.key});

  @override
  ConsumerState<SplitPdfScreen> createState() => _SplitPdfScreenState();
}

class _SplitPdfScreenState extends ConsumerState<SplitPdfScreen> {
  final _rangeController = TextEditingController();

  @override
  void dispose() {
    _rangeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(splitPdfControllerProvider);
    final controller = ref.read(splitPdfControllerProvider.notifier);
    final busy =
        state.status == SplitStatus.loading ||
        state.status == SplitStatus.splitting;
    final doc = state.document;

    return Scaffold(
      appBar: AppBar(title: const Text('Tách trang PDF')),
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
                    '${state.pageCount} trang · '
                    '${FileUtils.formatSize(state.file!.size)}',
                  ),
            trailing: OutlinedButton(
              onPressed: busy ? null : controller.pickFile,
              child: Text(state.file == null ? 'Chọn file' : 'Đổi file'),
            ),
          ),
          if (doc != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _rangeController,
                      decoration: const InputDecoration(
                        hintText: 'Nhập trang, ví dụ: 1-3, 5',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: controller.applyRange,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.check),
                    tooltip: 'Áp dụng',
                    onPressed: () =>
                        controller.applyRange(_rangeController.text),
                  ),
                  TextButton(
                    onPressed: controller.selectAll,
                    child: const Text('Tất cả'),
                  ),
                  TextButton(
                    onPressed: controller.clearSelection,
                    child: const Text('Bỏ chọn'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.7,
                ),
                itemCount: state.pageCount,
                itemBuilder: (context, i) => _PageTile(
                  document: doc,
                  index: i,
                  selected: state.selected.contains(i),
                  onTap: busy ? null : () => controller.toggle(i),
                ),
              ),
            ),
          ] else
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
          if (state.status == SplitStatus.success && state.outputPath != null)
            ResultBar(path: state.outputPath!, title: 'Tách thành công'),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: state.selected.isNotEmpty && !busy
                    ? () => controller.split(
                        requestUnlock: () => showUnlockDialog(context),
                      )
                    : null,
                child: state.status == SplitStatus.splitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('Tách ${state.selected.length} trang đã chọn'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.document,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final PdfDocument document;
  final int index;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? color : Colors.black12,
                width: selected ? 3 : 1,
              ),
              borderRadius: BorderRadius.circular(6),
              color: Colors.white,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: PdfPageView(document: document, pageNumber: index + 1),
            ),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${index + 1}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
          if (selected)
            Positioned(
              right: 4,
              top: 4,
              child: Icon(Icons.check_circle, color: color),
            ),
        ],
      ),
    );
  }
}
