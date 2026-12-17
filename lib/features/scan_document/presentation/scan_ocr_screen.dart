import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../application/scan_document_controller.dart';

/// Kết quả OCR: ảnh gốc ở trên (chạm để phóng), văn bản sửa được ở dưới,
/// dải nút Sao chép / Lưu .TXT / PDF tìm kiếm được ở cuối.
class ScanOcrScreen extends StatefulWidget {
  const ScanOcrScreen({
    super.key,
    required this.imagePath,
    required this.initialText,
    required this.controller,
    required this.onSearchablePdf,
  });

  final String? imagePath;
  final String initialText;
  final ScanDocumentController controller;

  /// Xuất PDF tìm kiếm được cho mọi trang (đã gồm kiểm tra mở khoá).
  final Future<void> Function() onSearchablePdf;

  @override
  State<ScanOcrScreen> createState() => _ScanOcrScreenState();
}

class _ScanOcrScreenState extends State<ScanOcrScreen> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initialText,
  );
  bool _bigImage = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final image = widget.imagePath;
    final screenH = MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Văn bản nhận dạng'),
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Chia sẻ văn bản',
            icon: const Icon(LucideIcons.share2),
            onPressed: () =>
                SharePlus.instance.share(ShareParams(text: _text.text)),
          ),
        ],
      ),
      body: Column(
        children: [
          if (image != null)
            GestureDetector(
              onTap: () => setState(() => _bigImage = !_bigImage),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: _bigImage ? screenH * 0.5 : screenH * 0.26,
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                decoration: BoxDecoration(
                  color: AppColors.studioBar,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.studioBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.file(File(image), fit: BoxFit.contain),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Xử lý trên máy, không gửi lên mạng. Chạm vào chữ để sửa.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.studioBar,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.studioBorder),
              ),
              child: TextField(
                controller: _text,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: text.bodyLarge,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _text.text),
                        );
                        if (mounted) _toast('Đã sao chép');
                      },
                      icon: const Icon(LucideIcons.copy, size: 18),
                      label: const Text('Sao chép'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final path = await widget.controller.saveText(
                          _text.text,
                        );
                        if (path == null || !mounted) return;
                        await SharePlus.instance.share(
                          ShareParams(files: [XFile(path)]),
                        );
                      },
                      icon: const Icon(LucideIcons.fileDown, size: 18),
                      label: const Text('Lưu .TXT'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await widget.onSearchablePdf();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(LucideIcons.fileSearch, size: 18),
                      label: const Text('PDF tìm kiếm'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
