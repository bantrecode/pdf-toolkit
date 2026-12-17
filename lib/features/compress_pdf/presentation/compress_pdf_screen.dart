import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/result_bar.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/compress_pdf_controller.dart';
import '../data/pdf_compress_service.dart';

class CompressPdfScreen extends ConsumerWidget {
  const CompressPdfScreen({super.key});

  static const _options = <(CompressionLevel, String, String)>[
    (CompressionLevel.low, 'Nén nhẹ (Giữ nét)', 'Chất lượng cao, giảm ít'),
    (
      CompressionLevel.medium,
      'Nén tiêu chuẩn (Khuyên dùng)',
      'Cân bằng giữa nét và dung lượng',
    ),
    (
      CompressionLevel.high,
      'Nén tối đa (Dung lượng nhỏ nhất)',
      'Giảm nhiều nhất, ảnh mờ hơn',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(compressPdfControllerProvider);
    final controller = ref.read(compressPdfControllerProvider.notifier);
    final busy = state.status == CompressStatus.compressing;
    final result = state.result;

    return Scaffold(
      appBar: AppBar(title: const Text('Nén PDF')),
      body: ListView(
        padding: const EdgeInsets.all(12),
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
                : Text(FileUtils.formatSize(state.file!.size)),
            trailing: OutlinedButton(
              onPressed: busy ? null : controller.pickFile,
              child: Text(state.file == null ? 'Chọn file' : 'Đổi file'),
            ),
          ),
          const SizedBox(height: 8),
          RadioGroup<CompressionLevel>(
            groupValue: state.level,
            onChanged: (v) {
              if (!busy && v != null) controller.setLevel(v);
            },
            child: Column(
              children: [
                for (final (level, title, sub) in _options)
                  Card(
                    child: RadioListTile<CompressionLevel>(
                      value: level,
                      title: Text(title),
                      subtitle: Text(sub),
                    ),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Lưu ý: khi nén, các trang được chuyển thành ảnh nên sẽ không '
              'còn chọn/tìm kiếm được chữ trong file.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          if (busy) ...[
            LinearProgressIndicator(value: state.progress),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.totalPages == 0
                    ? 'Đang chuẩn bị...'
                    : 'Đang xử lý trang ${state.currentPage + 1 > state.totalPages ? state.totalPages : state.currentPage + 1}/${state.totalPages}',
              ),
            ),
          ],
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (result != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      '${result.originalMb.toStringAsFixed(1)} MB  →  '
                      '${result.compressedMb.toStringAsFixed(1)} MB',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      result.isSmaller
                          ? 'Giảm ${result.reducedPercent.round()}%'
                          : 'File không nhỏ đi so với bản gốc, '
                                'bạn nên giữ file gốc hoặc thử mức nén mạnh hơn.',
                      style: TextStyle(
                        color: result.isSmaller ? Colors.green : Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ResultBar(path: result.outputPath, title: 'Nén xong'),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: state.file != null && !busy
              ? () => controller.compress(
                  requestUnlock: () => showUnlockDialog(context),
                )
              : null,
          child: const Text('Bắt đầu nén'),
        ),
      ),
    );
  }
}
