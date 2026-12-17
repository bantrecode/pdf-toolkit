import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/platform_support.dart';
import '../../../core/utils/signature_placement.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/result_bar.dart';
import '../../signature/presentation/signature_place_screen.dart';
import '../../unlock/presentation/unlock_dialog.dart';
import '../application/scan_document_controller.dart';
import '../data/ocr_service.dart';
import '../data/scan_eraser.dart';
import '../data/scan_image_processor.dart';
import 'scan_eraser_screen.dart';
import 'scan_ocr_screen.dart';
import 'scan_perspective_screen.dart';
import 'scan_tool_panels.dart';
import 'studio_widgets.dart';

/// Studio chỉnh sửa trang quét (nền tối). Chỉ hiển thị và bắt sự kiện;
/// logic nằm ở ScanDocumentController.
class ScanDocumentScreen extends ConsumerStatefulWidget {
  const ScanDocumentScreen({super.key});

  @override
  ConsumerState<ScanDocumentScreen> createState() => _ScanDocumentScreenState();
}

class _ScanDocumentScreenState extends ConsumerState<ScanDocumentScreen> {
  final PageController _pager = PageController();

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _syncPager(int index) {
    if (!_pager.hasClients) return;
    final shown = (_pager.page ?? _pager.initialPage.toDouble()).round();
    if (shown != index) {
      _pager.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scanDocumentControllerProvider);
    final controller = ref.read(scanDocumentControllerProvider.notifier);
    final current = state.current;
    final mobile = PlatformSupport.supportsCameraAndCrop;
    ref.listen(scanDocumentControllerProvider.select((s) => s.selected), (
      _,
      next,
    ) {
      _syncPager(next);
    });

    return Theme(
      data: AppTheme.studio,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Quay lại',
              icon: const Icon(LucideIcons.chevronLeft),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            centerTitle: true,
            title: current == null
                ? const Text('Quét tài liệu')
                : PagePill(
                    current: state.selected + 1,
                    total: state.pages.length,
                  ),
            actions: current == null
                ? null
                : [
                    IconButton(
                      tooltip: mobile ? 'Quét thêm trang' : 'Thêm ảnh',
                      icon: const Icon(LucideIcons.plus),
                      onPressed: state.busy ? null : controller.scan,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 12, left: 4),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onPressed: state.canExport
                            ? () => _showExport(context, ref)
                            : null,
                        child: Text(state.busy ? 'Đang xuất...' : 'Xuất file'),
                      ),
                    ),
                  ],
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
                    Expanded(
                      child: PageView.builder(
                        controller: _pager,
                        itemCount: state.pages.length,
                        onPageChanged: controller.select,
                        itemBuilder: (_, i) => _PageCanvas(
                          key: ValueKey(state.pages[i].id),
                          page: state.pages[i],
                        ),
                      ),
                    ),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          state.error!,
                          style: const TextStyle(color: Color(0xFFF87171)),
                        ),
                      ),
                    if (state.status == ScanStatus.success &&
                        state.outputPath != null)
                      ResultBar(path: state.outputPath!, title: 'Đã xuất PDF'),
                    if (state.busy)
                      LinearProgressIndicator(value: state.progress),
                    _Thumbnails(state: state, controller: controller),
                    _StudioToolbar(
                      enabled: !state.busy,
                      canCrop: mobile,
                      canOcr: OcrService.isSupported,
                      onPerspective: () => _runPerspective(context, controller),
                      onFilters: () => showAppBottomSheet<void>(
                        context: context,
                        title: 'Bộ lọc',
                        builder: (_) => const FilterPanel(),
                      ),
                      onRotate: controller.rotate,
                      onCrop: controller.crop,
                      onAdjust: () => showAppBottomSheet<void>(
                        context: context,
                        title: 'Độ sáng / Tương phản',
                        builder: (_) => const AdjustPanel(),
                      ),
                      onErase: () => _runEraser(context, controller),
                      onWatermark: () => showAppBottomSheet<void>(
                        context: context,
                        title: 'Đóng dấu',
                        builder: (_) => const WatermarkPanel(),
                      ),
                      onSign: () => _runSign(context, controller, current),
                      onOcr: () => _runOcr(context, ref),
                      onDelete: controller.removeCurrent,
                    ),
                    const SafeArea(top: false, child: SizedBox(height: 4)),
                  ],
                ),
        ),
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        EmptyStateWidget(
          icon: LucideIcons.scanLine,
          title: mobile ? 'Bắt đầu quét' : 'Chọn ảnh tài liệu',
          message: mobile
              ? 'Chụp giấy tờ, ứng dụng tự nhận cạnh giấy, cắt thẳng và làm rõ chữ.'
              : 'Chọn ảnh chụp tài liệu để làm rõ chữ và xuất thành PDF.',
          actionLabel: mobile ? 'Mở máy quét' : 'Chọn ảnh',
          onAction: onScan,
        ),
        if (mobile)
          TextButton(
            onPressed: onImport,
            child: const Text('Nhập ảnh từ file'),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error!,
              style: const TextStyle(color: Color(0xFFF87171)),
            ),
          ),
      ],
    );
  }
}

/// Một trang trong PageView: chụm để phóng; chỉ cho kéo khi đã phóng to
/// (để vuốt ngang vẫn chuyển được trang).
class _PageCanvas extends StatefulWidget {
  const _PageCanvas({super.key, required this.page});
  final ScanPage page;

  @override
  State<_PageCanvas> createState() => _PageCanvasState();
}

class _PageCanvasState extends State<_PageCanvas> {
  final TransformationController _tc = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      final z = _tc.value.getMaxScaleOnAxis() > 1.02;
      if (z != _zoomed) setState(() => _zoomed = z);
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final path = page.previewPath;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (path != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: InteractiveViewer(
              transformationController: _tc,
              maxScale: 5,
              panEnabled: _zoomed,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Image.file(
                  File(path),
                  key: ValueKey(path),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        if (page.processing || path == null) const CircularProgressIndicator(),
        if (page.signatures.isNotEmpty)
          Positioned(
            top: 6,
            right: 14,
            child: Chip(
              avatar: const Icon(LucideIcons.penLine, size: 14),
              label: Text('${page.signatures.length} chữ ký'),
            ),
          ),
      ],
    );
  }
}

/// Thanh công cụ cuộn ngang: icon phía trên, chữ nhỏ phía dưới.
class _StudioToolbar extends StatelessWidget {
  const _StudioToolbar({
    required this.enabled,
    required this.canCrop,
    required this.canOcr,
    required this.onPerspective,
    required this.onFilters,
    required this.onRotate,
    required this.onCrop,
    required this.onAdjust,
    required this.onErase,
    required this.onWatermark,
    required this.onSign,
    required this.onOcr,
    required this.onDelete,
  });

  final bool enabled;
  final bool canCrop;
  final bool canOcr;
  final VoidCallback onPerspective;
  final VoidCallback onFilters;
  final VoidCallback onRotate;
  final VoidCallback onCrop;
  final VoidCallback onAdjust;
  final VoidCallback onErase;
  final VoidCallback onWatermark;
  final VoidCallback onSign;
  final VoidCallback onOcr;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    VoidCallback? on(VoidCallback f) => enabled ? f : null;
    return Container(
      height: 70,
      decoration: const BoxDecoration(
        color: AppColors.studioBar,
        border: Border(top: BorderSide(color: AppColors.studioBorder)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        children: [
          StudioToolButton(
            icon: LucideIcons.scan,
            label: 'Chỉnh 4 góc',
            onTap: on(onPerspective),
          ),
          StudioToolButton(
            icon: LucideIcons.wandSparkles,
            label: 'Bộ lọc',
            onTap: on(onFilters),
          ),
          StudioToolButton(
            icon: LucideIcons.rotateCw,
            label: 'Xoay',
            onTap: on(onRotate),
          ),
          if (canCrop)
            StudioToolButton(
              icon: LucideIcons.crop,
              label: 'Cắt',
              onTap: on(onCrop),
            ),
          StudioToolButton(
            icon: LucideIcons.sunMedium,
            label: 'Sáng / TP',
            onTap: on(onAdjust),
          ),
          StudioToolButton(
            icon: LucideIcons.eraser,
            label: 'Bút xoá',
            onTap: on(onErase),
          ),
          StudioToolButton(
            icon: LucideIcons.stamp,
            label: 'Đóng dấu',
            onTap: on(onWatermark),
          ),
          StudioToolButton(
            icon: LucideIcons.penLine,
            label: 'Ký tên',
            onTap: on(onSign),
          ),
          if (canOcr)
            StudioToolButton(
              icon: LucideIcons.textSelect,
              label: 'OCR',
              onTap: on(onOcr),
            ),
          StudioToolButton(
            icon: LucideIcons.trash2,
            label: 'Xoá trang',
            onTap: on(onDelete),
          ),
        ],
      ),
    );
  }
}

/// Bảng "Xuất file": khổ giấy + PDF / PDF tìm kiếm được / ảnh JPG.
Future<void> _showExport(BuildContext context, WidgetRef ref) {
  return showAppBottomSheet<void>(
    context: context,
    title: 'Xuất file',
    builder: (sheet) => Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(scanDocumentControllerProvider);
        final controller = ref.read(scanDocumentControllerProvider.notifier);
        final canOcr = OcrService.isSupported;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Khổ giấy', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<ScanPaper>(
              showSelectedIcon: false,
              segments: [
                for (final v in ScanPaper.values)
                  ButtonSegment(value: v, label: Text(v.label)),
              ],
              selected: {state.paper},
              onSelectionChanged: (s) => controller.setPaper(s.first),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                controller.export(
                  requestUnlock: () => showUnlockDialog(context),
                );
              },
              icon: const Icon(LucideIcons.fileText, size: 18),
              label: Text('Xuất PDF (${state.pages.length} trang)'),
            ),
            if (canOcr) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  controller.export(
                    requestUnlock: () => showUnlockDialog(context),
                    searchable: true,
                  );
                },
                icon: const Icon(LucideIcons.fileSearch, size: 18),
                label: const Text('PDF tìm kiếm được'),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                _saveImages(context, controller);
              },
              icon: const Icon(LucideIcons.images, size: 18),
              label: const Text('Lưu ảnh JPG'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> _saveImages(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final paths = await controller.exportImages();
  if (paths.isEmpty) return;
  await SharePlus.instance.share(
    ShareParams(files: [for (final p in paths) XFile(p)]),
  );
}

Future<void> _runPerspective(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final base = await controller.prepareEditBase();
  if (base == null || !context.mounted) return;
  final quad = await pushStudio<List<double>>(
    context,
    (_) => ScanPerspectiveScreen(basePath: base),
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
  final result = await pushStudio<List<SignaturePlacement>>(
    context,
    (_) => SignaturePlaceScreen(imagePath: base, initial: page.signatures),
  );
  if (result != null) controller.setSignatures(result);
}

Future<void> _runEraser(
  BuildContext context,
  ScanDocumentController controller,
) async {
  final base = await controller.prepareEditBase();
  if (base == null || !context.mounted) return;
  final strokes = await pushStudio<List<EraseStroke>>(
    context,
    (_) => ScanEraserScreen(
      basePath: base,
      render: (s) => controller.renderErasePreview(base, s),
    ),
  );
  if (strokes == null || strokes.isEmpty) return;
  await controller.applyErase(strokes);
}

Future<void> _runOcr(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(scanDocumentControllerProvider.notifier);
  final image = ref.read(scanDocumentControllerProvider).current?.previewPath;
  final text = await controller.recognizeText();
  if (text == null || !context.mounted) return;
  await pushStudio<void>(
    context,
    (_) => ScanOcrScreen(
      imagePath: image,
      initialText: text,
      controller: controller,
      onSearchablePdf: () => controller.export(
        requestUnlock: () => showUnlockDialog(context),
        searchable: true,
      ),
    ),
  );
}

class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.state, required this.controller});

  final ScanState state;
  final ScanDocumentController controller;

  @override
  Widget build(BuildContext context) {
    if (state.pages.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 64,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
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
                      color: selected
                          ? AppColors.studioAccent
                          : AppColors.studioBorder,
                      width: selected ? 2.5 : 1,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: path == null
                        ? const SizedBox.shrink()
                        : Image.file(
                            File(path),
                            fit: BoxFit.cover,
                            cacheWidth: 140,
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
