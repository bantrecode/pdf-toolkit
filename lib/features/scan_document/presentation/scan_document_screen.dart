import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/platform_support.dart';
import '../../../core/widgets/result_bar.dart';
import '../../../core/widgets/watermark_settings.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../../../core/utils/signature_placement.dart';
import '../../signature/presentation/signature_place_screen.dart';
import '../application/scan_document_controller.dart';
import '../data/ocr_service.dart';
import '../data/scan_eraser.dart';
import 'scan_eraser_screen.dart';
import 'scan_perspective_screen.dart';
import '../data/scan_image_processor.dart';

/// Chỉ hiển thị và bắt sự kiện; logic nằm ở ScanDocumentController.
class ScanDocumentScreen extends ConsumerWidget {
  const ScanDocumentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scanDocumentControllerProvider);
    final controller = ref.read(scanDocumentControllerProvider.notifier);
    final current = state.current;
    final mobile = PlatformSupport.supportsCameraAndCrop;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.pages.isEmpty
              ? 'Quét tài liệu'
              : 'Quét tài liệu (${state.selected + 1}/${state.pages.length})',
        ),
      ),
      body: current == null
          ? _EmptyState(
              mobile: mobile,
              onScan: controller.scan,
              onImport: controller.importImages,
              error: state.error,
            )
          : Column(
              children: [
                Expanded(child: _PagePreview(page: current)),
                if (state.error != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      state.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (state.status == ScanStatus.success &&
                    state.outputPath != null)
                  ResultBar(path: state.outputPath!, title: 'Đã xuất PDF'),
                _FilterBar(
                  selected: current.filter,
                  enabled: !state.busy,
                  onSelect: (f) => controller.setFilter(f),
                  onApplyAll: () =>
                      controller.setFilter(current.filter, allPages: true),
                ),
                _ToolBar(
                  enabled: !state.busy,
                  canCrop: mobile,
                  canOcr: OcrService.isSupported,
                  onErase: () => _runEraser(context, controller),
                  onPerspective: () => _runPerspective(context, controller),
                  onWatermark: () => _showWatermark(context),
                  onSign: () => _runSign(context, controller, current),
                  onSearchablePdf: () => controller.export(
                    requestUnlock: () => showUnlockDialog(context),
                    searchable: true,
                  ),
                  onRotate: controller.rotate,
                  onCrop: controller.crop,
                  onAdjust: () => _showAdjust(context, current, controller),
                  onOcr: () => _runOcr(context, controller),
                  onSaveImages: () => _saveImages(context, controller),
                  onDelete: controller.removeCurrent,
                ),
                _Thumbnails(state: state, controller: controller),
                if (state.busy) LinearProgressIndicator(value: state.progress),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SegmentedButton<ScanPaper>(
                    showSelectedIcon: false,
                    segments: [
                      for (final v in ScanPaper.values)
                        ButtonSegment(value: v, label: Text(v.label)),
                    ],
                    selected: {state.paper},
                    onSelectionChanged: state.busy
                        ? null
                        : (s) => controller.setPaper(s.first),
                  ),
                ),
                SafeArea(
                  minimum: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: state.busy ? null : controller.scan,
                        icon: Icon(
                          mobile
                              ? Icons.add_a_photo_outlined
                              : Icons.add_photo_alternate_outlined,
                        ),
                        label: Text(mobile ? 'Quét thêm' : 'Thêm ảnh'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: state.canExport
                              ? () => controller.export(
                                  requestUnlock: () =>
                                      showUnlockDialog(context),
                                )
                              : null,
                          child: Text(
                            state.busy
                                ? 'Đang xuất...'
                                : 'Xuất PDF (${state.pages.length} trang)',
                          ),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.mobile,
    required this.onScan,
    required this.onImport,
    required this.error,
  });

  final bool mobile;
  final VoidCallback onScan;
  final VoidCallback onImport;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.document_scanner_outlined, size: 72),
            const SizedBox(height: 16),
            Text(
              mobile
                  ? 'Chụp giấy tờ, ứng dụng tự nhận diện cạnh giấy,\ncắt thẳng và làm rõ chữ.'
                  : 'Chọn ảnh chụp tài liệu để làm rõ chữ và xuất thành PDF.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onScan,
              icon: Icon(mobile ? Icons.photo_camera : Icons.image_outlined),
              label: Text(mobile ? 'Bắt đầu quét' : 'Chọn ảnh'),
            ),
            if (mobile) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onImport,
                child: const Text('Nhập ảnh từ file'),
              ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PagePreview extends StatelessWidget {
  const _PagePreview({required this.page});
  final ScanPage page;

  @override
  Widget build(BuildContext context) {
    final path = page.previewPath;
    return Container(
      color: Colors.black12,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (path != null)
            InteractiveViewer(
              maxScale: 5,
              child: Image.file(
                File(path),
                key: ValueKey(path),
                fit: BoxFit.contain,
              ),
            ),
          if (page.processing || path == null)
            const CircularProgressIndicator(),
          if (page.signatures.isNotEmpty)
            Positioned(
              top: 8,
              right: 8,
              child: Chip(
                avatar: const Icon(Icons.draw_outlined, size: 16),
                label: Text('${page.signatures.length} chữ ký'),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.enabled,
    required this.onSelect,
    required this.onApplyAll,
  });

  final ScanFilter selected;
  final bool enabled;
  final ValueChanged<ScanFilter> onSelect;
  final VoidCallback onApplyAll;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final f in ScanFilter.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: ChoiceChip(
                label: Text(f.label),
                selected: f == selected,
                onSelected: enabled ? (_) => onSelect(f) : null,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: ActionChip(
              avatar: const Icon(Icons.done_all, size: 18),
              label: const Text('Áp dụng mọi trang'),
              onPressed: enabled ? onApplyAll : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({
    required this.enabled,
    required this.canCrop,
    required this.canOcr,
    required this.onErase,
    required this.onPerspective,
    required this.onWatermark,
    required this.onSign,
    required this.onSearchablePdf,
    required this.onRotate,
    required this.onCrop,
    required this.onAdjust,
    required this.onOcr,
    required this.onSaveImages,
    required this.onDelete,
  });

  final bool enabled;
  final bool canCrop;
  final bool canOcr;
  final VoidCallback onErase;
  final VoidCallback onPerspective;
  final VoidCallback onWatermark;
  final VoidCallback onSign;
  final VoidCallback onSearchablePdf;
  final VoidCallback onRotate;
  final VoidCallback onCrop;
  final VoidCallback onAdjust;
  final VoidCallback onOcr;
  final VoidCallback onSaveImages;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label, VoidCallback onTap) =>
        TextButton.icon(
          onPressed: enabled ? onTap : null,
          icon: Icon(icon),
          label: Text(label),
        );
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          item(Icons.rotate_right, 'Xoay', onRotate),
          if (canCrop) item(Icons.crop, 'Cắt', onCrop),
          item(Icons.tune, 'Sáng / Tương phản', onAdjust),
          item(Icons.crop_free, 'Chỉnh 4 góc', onPerspective),
          item(Icons.cleaning_services_outlined, 'Bút xoá', onErase),
          item(Icons.draw_outlined, 'Ký tên', onSign),
          item(Icons.branding_watermark_outlined, 'Đóng dấu', onWatermark),
          if (canOcr) item(Icons.text_snippet_outlined, 'Trích văn bản', onOcr),
          if (canOcr)
            item(
              Icons.picture_as_pdf_outlined,
              'PDF tìm kiếm được',
              onSearchablePdf,
            ),
          item(Icons.photo_library_outlined, 'Lưu ảnh JPG', onSaveImages),
          item(Icons.delete_outline, 'Xoá trang', onDelete),
        ],
      ),
    );
  }
}

Future<void> _showAdjust(
  BuildContext context,
  ScanPage page,
  ScanDocumentController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    builder: (_) => _AdjustSheet(page: page, controller: controller),
  );
}

class _AdjustSheet extends StatefulWidget {
  const _AdjustSheet({required this.page, required this.controller});
  final ScanPage page;
  final ScanDocumentController controller;

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  late double _brightness = widget.page.brightness.toDouble();
  late double _contrast = widget.page.contrast;

  void _apply({bool all = false}) => widget.controller.setAdjust(
    _brightness.round(),
    _contrast,
    allPages: all,
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 90, child: Text('Độ sáng')),
                Expanded(
                  child: Slider(
                    min: -100,
                    max: 100,
                    divisions: 40,
                    value: _brightness,
                    label: _brightness.round().toString(),
                    onChanged: (v) => setState(() => _brightness = v),
                    onChangeEnd: (_) => _apply(),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 90, child: Text('Tương phản')),
                Expanded(
                  child: Slider(
                    min: 0.5,
                    max: 2.0,
                    divisions: 30,
                    value: _contrast,
                    label: _contrast.toStringAsFixed(2),
                    onChanged: (v) => setState(() => _contrast = v),
                    onChangeEnd: (_) => _apply(),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _brightness = 0;
                      _contrast = 1.0;
                    });
                    _apply();
                  },
                  child: const Text('Đặt lại'),
                ),
                TextButton(
                  onPressed: () {
                    _apply(all: true);
                    Navigator.of(context).pop();
                  },
                  child: const Text('Áp dụng mọi trang'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Xong'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _runPerspective(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final base = await controller.prepareEditBase();
  if (base == null || !context.mounted) return;
  final quad = await Navigator.of(context).push<List<double>>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScanPerspectiveScreen(basePath: base),
    ),
  );
  if (quad == null) return;
  await controller.applyPerspective(quad);
}

Future<void> _runSign(
  BuildContext context,
  ScanDocumentController controller,
  ScanPage page,
) async {
  final base = controller.signatureBase();
  if (base == null) return;
  final result = await Navigator.of(context).push<List<SignaturePlacement>>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          SignaturePlaceScreen(imagePath: base, initial: page.signatures),
    ),
  );
  if (result != null) controller.setSignatures(result);
}

Future<void> _showWatermark(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _WatermarkSheet(),
);

/// Bật/tắt và chỉnh dấu chữ sẽ đóng lên mọi trang khi xuất PDF hoặc ảnh JPG.
class _WatermarkSheet extends ConsumerWidget {
  const _WatermarkSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scanDocumentControllerProvider);
    final controller = ref.read(scanDocumentControllerProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Đóng dấu chống giả mạo'),
                subtitle: const Text(
                  'Áp dụng cho mọi trang khi xuất PDF / ảnh JPG',
                ),
                value: state.watermarkOn,
                onChanged: controller.setWatermarkOn,
              ),
              if (state.watermarkOn)
                WatermarkSettings(
                  value: state.watermark,
                  onChanged: controller.setWatermark,
                  previewAspect: 595 / 300,
                  previewWidthPt: 595,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _runEraser(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final base = await controller.prepareEditBase();
  if (base == null || !context.mounted) return;
  final strokes = await Navigator.of(context).push<List<EraseStroke>>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ScanEraserScreen(
        basePath: base,
        render: (s) => controller.renderErasePreview(base, s),
      ),
    ),
  );
  if (strokes == null || strokes.isEmpty) return;
  await controller.applyErase(strokes);
}

Future<void> _runOcr(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final text = await controller.recognizeText();
  if (text == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _OcrSheet(initialText: text, controller: controller),
  );
}

/// Văn bản OCR có thể sửa nhanh, sao chép, chia sẻ hoặc lưu thành .txt.
class _OcrSheet extends StatefulWidget {
  const _OcrSheet({required this.initialText, required this.controller});

  final String initialText;
  final ScanDocumentController controller;

  @override
  State<_OcrSheet> createState() => _OcrSheetState();
}

class _OcrSheetState extends State<_OcrSheet> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            ListTile(
              title: const Text('Văn bản nhận dạng'),
              subtitle: const Text(
                'Xử lý trên máy, không gửi lên mạng. Chạm vào chữ để sửa.',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.copy),
                    tooltip: 'Sao chép',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _text.text));
                      if (mounted) _toast('Đã sao chép');
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.save_alt),
                    tooltip: 'Lưu file .txt và chia sẻ',
                    onPressed: () async {
                      final path = await widget.controller.saveText(_text.text);
                      if (path == null || !mounted) return;
                      await SharePlus.instance.share(
                        ShareParams(files: [XFile(path)]),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.share),
                    tooltip: 'Chia sẻ văn bản',
                    onPressed: () =>
                        SharePlus.instance.share(ShareParams(text: _text.text)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _text,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(border: InputBorder.none),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _saveImages(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final paths = await controller.exportImages();
  if (paths.isEmpty || !context.mounted) return;
  await SharePlus.instance.share(
    ShareParams(files: [for (final p in paths) XFile(p)]),
  );
}

class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.state, required this.controller});

  final ScanState state;
  final ScanDocumentController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 84,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        buildDefaultDragHandles: true,
        itemCount: state.pages.length,
        onReorderItem: state.busy ? (_, _) {} : controller.reorder,
        itemBuilder: (context, i) {
          final page = state.pages[i];
          final selected = i == state.selected;
          final path = page.previewPath;
          return Padding(
            key: ValueKey(page.id),
            padding: const EdgeInsets.all(4),
            child: GestureDetector(
              onTap: () => controller.select(i),
              child: AspectRatio(
                aspectRatio: 0.75,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: selected ? scheme.primary : scheme.outlineVariant,
                      width: selected ? 3 : 1,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: path == null
                        ? const Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : Image.file(
                            File(path),
                            fit: BoxFit.cover,
                            cacheWidth: 160,
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
