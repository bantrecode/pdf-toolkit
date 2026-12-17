import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../pdf_tools/presentation/pdf_tools_screen.dart';
import '../../pdf_viewer/presentation/pdf_viewer_screen.dart';
import '../application/recent_files_provider.dart';
import '../data/recent_files_service.dart';

String formatDateTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Thẻ ngang: thumbnail trang đầu, tên + ngày giờ + dung lượng, nút 3 chấm.
class RecentFileTile extends ConsumerWidget {
  const RecentFileTile({super.key, required this.file});
  final RecentFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    void open() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(path: file.path, title: file.name),
      ),
    );
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _Thumbnail(path: file.path),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatDateTime(file.modified)} · '
                      '${FileUtils.formatSize(file.size)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Tuỳ chọn',
                icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                onPressed: () => _showActions(context, ref, file, open),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.blue.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: PdfDocumentViewBuilder.file(
        path,
        builder: (context, document) =>
            PdfPageView(document: document, pageNumber: 1, maximumDpi: 100),
        errorBuilder: (_, _, _) =>
            const Icon(LucideIcons.fileText, color: AppColors.primary),
        loadingBuilder: (_) => const SizedBox.shrink(),
      ),
    );
  }
}

Future<void> _showActions(
  BuildContext context,
  WidgetRef ref,
  RecentFile file,
  VoidCallback open,
) {
  Widget action(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: color ?? AppColors.textPrimary),
    title: Text(label, style: TextStyle(color: color)),
    onTap: onTap,
  );

  return showAppBottomSheet<void>(
    context: context,
    title: file.name,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        action(LucideIcons.eye, 'Xem', () {
          Navigator.pop(sheet);
          open();
        }),
        action(LucideIcons.pencil, 'Đổi tên', () async {
          Navigator.pop(sheet);
          await _rename(context, ref, file);
        }),
        action(LucideIcons.share2, 'Chia sẻ', () {
          Navigator.pop(sheet);
          SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
        }),
        action(LucideIcons.stamp, 'Đóng dấu / Ký tên', () {
          Navigator.pop(sheet);
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const PdfToolsScreen()));
        }),
        action(LucideIcons.trash2, 'Xoá', () async {
          Navigator.pop(sheet);
          await _delete(context, ref, file);
        }, color: AppColors.error),
      ],
    ),
  );
}

Future<void> _rename(
  BuildContext context,
  WidgetRef ref,
  RecentFile file,
) async {
  final controller = TextEditingController(
    text: file.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), ''),
  );
  final name = await showAppBottomSheet<String>(
    context: context,
    title: 'Đổi tên file',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(suffixText: '.pdf'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(sheet, controller.text),
          child: const Text('Lưu tên'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (name == null || !context.mounted) return;
  try {
    await ref.read(recentFilesServiceProvider).rename(file.path, name);
    ref.invalidate(recentFilesProvider);
  } on AppException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  RecentFile file,
) async {
  final ok = await showAppBottomSheet<bool>(
    context: context,
    title: 'Xoá file này?',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(file.name, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.pop(sheet, true),
          child: const Text('Xoá'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.pop(sheet, false),
          child: const Text('Giữ lại'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  await ref.read(recentFilesServiceProvider).delete(file.path);
  ref.invalidate(recentFilesProvider);
}
