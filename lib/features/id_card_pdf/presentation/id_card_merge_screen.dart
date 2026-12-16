import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/platform_support.dart';
import '../../pdf_viewer/presentation/pdf_viewer_screen.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/id_card_controller.dart';

class IdCardMergeScreen extends ConsumerWidget {
  const IdCardMergeScreen({super.key});

  Future<void> _choose(
      BuildContext context, IdCardController controller, CardSide side) async {
    if (!PlatformSupport.supportsCameraAndCrop) {
      await controller.pickImage(side, ImageSource.gallery);
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Chọn từ thư viện'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await controller.pickImage(side, source);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(idCardControllerProvider);
    final controller = ref.read(idCardControllerProvider.notifier);
    final exporting = state.status == IdCardStatus.exporting;

    return Scaffold(
      appBar: AppBar(title: const Text('Ghép CCCD vào A4')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _CardSlot(
            label: 'Chọn Mặt Trước',
            path: state.frontPath,
            onTap: exporting
                ? null
                : () => _choose(context, controller, CardSide.front),
          ),
          const SizedBox(height: 16),
          _CardSlot(
            label: 'Chọn Mặt Sau',
            path: state.backPath,
            onTap: exporting
                ? null
                : () => _choose(context, controller, CardSide.back),
          ),
          SwitchListTile(
            title: const Text('Thêm khung viền mờ quanh thẻ'),
            subtitle: const Text('Giúp cắt giấy dễ hơn sau khi in'),
            value: state.softBorder,
            onChanged: exporting ? null : controller.setSoftBorder,
          ),
          if (!PlatformSupport.supportsCameraAndCrop)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Trên máy tính ảnh sẽ được tự cắt giữa theo tỷ lệ thẻ. '
                'Hãy chọn ảnh đã cắt sát viền thẻ để kết quả đẹp nhất.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(state.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: state.canExport
              ? () async {
                  final out = await controller.export(
                      requestUnlock: () => showUnlockDialog(context));
                  if (out != null && context.mounted) {
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PdfViewerScreen(path: out)));
                  }
                }
              : null,
          child: exporting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Xuất file PDF A4'),
        ),
      ),
    );
  }
}

class _CardSlot extends StatelessWidget {
  const _CardSlot({required this.label, required this.path, required this.onTap});

  final String label;
  final String? path;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 85.6 / 54,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: path == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_a_photo_outlined, size: 36),
                      const SizedBox(height: 8),
                      Text(label),
                    ],
                  ),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.file(File(path!), fit: BoxFit.cover),
                ),
        ),
      ),
    );
  }
}
