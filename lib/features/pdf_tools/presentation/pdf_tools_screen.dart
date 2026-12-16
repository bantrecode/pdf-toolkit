import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/result_bar.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/pdf_tools_controller.dart';

class PdfToolsScreen extends ConsumerStatefulWidget {
  const PdfToolsScreen({super.key});

  @override
  ConsumerState<PdfToolsScreen> createState() => _PdfToolsScreenState();
}

class _PdfToolsScreenState extends ConsumerState<PdfToolsScreen> {
  final _watermark = TextEditingController();
  bool _pageNumbers = false;

  @override
  void dispose() {
    _watermark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pdfToolsControllerProvider);
    final c = ref.read(pdfToolsControllerProvider.notifier);
    final file = state.file;
    final ready = file != null && !state.busy;
    Future<bool> unlock() => showUnlockDialog(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Công cụ PDF')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ListTile(
            leading: const Icon(Icons.picture_as_pdf),
            title: Text(file?.name ?? 'Chưa chọn file',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: file == null ? null : Text(FileUtils.formatSize(file.size)),
            trailing: OutlinedButton(
              onPressed: state.busy ? null : c.pickFile,
              child: Text(file == null ? 'Chọn file' : 'Đổi file'),
            ),
          ),
          const Divider(),
          Card(
            child: ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('PDF → ảnh JPG'),
              subtitle: const Text('Mỗi trang một ảnh, ~150 dpi'),
              onTap: ready ? () => c.toImages(requestUnlock: unlock) : null,
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.text_snippet_outlined),
              title: const Text('PDF → văn bản'),
              subtitle: const Text('Lấy chữ có sẵn trong PDF (không phải PDF ảnh)'),
              onTap: ready ? () => c.extractText(requestUnlock: unlock) : null,
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Watermark & số trang',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _watermark,
                    decoration: const InputDecoration(
                      labelText: 'Chữ watermark (để trống nếu không cần)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _pageNumbers,
                    onChanged: (v) => setState(() => _pageNumbers = v ?? false),
                    title: const Text('Đánh số trang (1 / N)'),
                  ),
                  const Text(
                    'Lưu ý: các trang được chuyển thành ảnh nên sẽ không còn chọn được chữ.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: ready
                        ? () => c.stamp(
                              watermark: _watermark.text,
                              pageNumbers: _pageNumbers,
                              requestUnlock: unlock,
                            )
                        : null,
                    child: const Text('Chèn vào PDF'),
                  ),
                ],
              ),
            ),
          ),
          if (state.busy) LinearProgressIndicator(value: state.progress),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(state.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (state.status == ToolStatus.success) _Result(state: state),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.state});
  final PdfToolsState state;

  @override
  Widget build(BuildContext context) {
    final title = state.title ?? 'Hoàn tất';
    if (state.text != null) {
      return Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              title: Text(title),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: 'Sao chép',
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: state.text!)),
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'Chia sẻ',
                  onPressed: () =>
                      SharePlus.instance.share(ShareParams(text: state.text!)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SelectableText(state.text!),
            ),
          ],
        ),
      );
    }
    if (state.outputPaths.length == 1) {
      return ResultBar(path: state.outputPaths.first, title: title);
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.check_circle, color: Colors.green),
        title: Text(title),
        subtitle: Text('${state.outputPaths.length} ảnh'),
        trailing: IconButton(
          icon: const Icon(Icons.share),
          tooltip: 'Chia sẻ / Lưu',
          onPressed: () => SharePlus.instance
              .share(ShareParams(files: [for (final p in state.outputPaths) XFile(p)])),
        ),
      ),
    );
  }
}
