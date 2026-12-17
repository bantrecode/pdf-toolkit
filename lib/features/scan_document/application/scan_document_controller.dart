import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../providers/providers.dart';
import '../../unlock/application/unlock_controller.dart';
import '../data/document_scan_service.dart';
import '../../../core/utils/signature_placement.dart';
import '../../../core/utils/watermark.dart';
import '../data/perspective_warp.dart';
import '../data/scan_eraser.dart';
import '../data/scan_image_processor.dart';

class ScanPage {
  const ScanPage({
    required this.id,
    required this.originalPath,
    this.previewPath,
    this.filter = ScanFilter.enhanced,
    this.quarterTurns = 0,
    this.brightness = 0,
    this.contrast = 1.0,
    this.processing = false,
    this.signatures = const [],
  });

  final int id;
  final String originalPath;
  final String? previewPath;
  final ScanFilter filter;
  final int quarterTurns;
  final int brightness;
  final double contrast;
  final bool processing;

  /// Chữ ký đã đặt lên trang này (toạ độ chuẩn hoá theo trang đã xoay).
  final List<SignaturePlacement> signatures;

  ScanPage copyWith({
    String? originalPath,
    String? previewPath,
    ScanFilter? filter,
    int? quarterTurns,
    int? brightness,
    double? contrast,
    bool? processing,
    List<SignaturePlacement>? signatures,
  }) => ScanPage(
    id: id,
    originalPath: originalPath ?? this.originalPath,
    previewPath: previewPath ?? this.previewPath,
    filter: filter ?? this.filter,
    quarterTurns: quarterTurns ?? this.quarterTurns,
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    processing: processing ?? this.processing,
    signatures: signatures ?? this.signatures,
  );
}

enum ScanStatus { idle, exporting, success }

class ScanState {
  const ScanState({
    this.pages = const [],
    this.selected = 0,
    this.paper = ScanPaper.a4,
    this.watermarkOn = false,
    this.watermark = const WatermarkOptions(
      fontSize: 36,
      opacity: 0.25,
      text: 'BẢN SAO',
    ),
    this.status = ScanStatus.idle,
    this.progress,
    this.outputPath,
    this.error,
  });

  final List<ScanPage> pages;
  final int selected;
  final ScanPaper paper;
  final bool watermarkOn;
  final WatermarkOptions watermark;
  final ScanStatus status;
  final double? progress;
  final String? outputPath;
  final String? error;

  bool get busy => status == ScanStatus.exporting;
  bool get canExport => pages.isNotEmpty && !busy;
  ScanPage? get current =>
      pages.isEmpty ? null : pages[selected.clamp(0, pages.length - 1)];

  ScanState copyWith({
    List<ScanPage>? pages,
    int? selected,
    ScanPaper? paper,
    bool? watermarkOn,
    WatermarkOptions? watermark,
    ScanStatus? status,
    double? progress,
    String? outputPath,
    String? error,
    bool clearError = false,
    bool clearOutput = false,
    bool clearProgress = false,
  }) => ScanState(
    pages: pages ?? this.pages,
    selected: selected ?? this.selected,
    paper: paper ?? this.paper,
    watermarkOn: watermarkOn ?? this.watermarkOn,
    watermark: watermark ?? this.watermark,
    status: status ?? this.status,
    progress: clearProgress ? null : (progress ?? this.progress),
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

final scanDocumentControllerProvider =
    NotifierProvider.autoDispose<ScanDocumentController, ScanState>(
      ScanDocumentController.new,
    );

class ScanDocumentController extends Notifier<ScanState> {
  int _nextId = 0;

  @override
  ScanState build() {
    // Dọn ảnh tạm khi rời màn hình quét.
    final service = ref.read(documentScanServiceProvider);
    ref.onDispose(service.clearWork);
    return const ScanState();
  }

  DocumentScanService get _service => ref.read(documentScanServiceProvider);

  /// Mở máy quét (di động) hoặc chọn ảnh (desktop) rồi thêm trang.
  Future<void> scan() => _add(() => _service.scanWithCamera());

  /// Nhập ảnh có sẵn từ máy.
  Future<void> importImages() => _add(() => _service.pickImages());

  Future<void> _add(Future<List<String>> Function() source) async {
    try {
      final paths = await source();
      if (paths.isEmpty) return;
      final added = [
        for (final path in paths) ScanPage(id: _nextId++, originalPath: path),
      ];
      state = state.copyWith(
        pages: [...state.pages, ...added],
        selected: state.pages.length,
        clearError: true,
        clearOutput: true,
        status: ScanStatus.idle,
      );
      for (final page in added) {
        await _refresh(page.id);
      }
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
    } catch (_) {
      state = state.copyWith(error: 'Không lấy được ảnh, vui lòng thử lại');
    }
  }

  int _indexOf(int id) => state.pages.indexWhere((p) => p.id == id);

  void _update(int id, ScanPage Function(ScanPage) f) {
    final i = _indexOf(id);
    if (i < 0) return;
    final list = [...state.pages];
    list[i] = f(list[i]);
    state = state.copyWith(pages: list, clearOutput: true);
  }

  /// Tạo lại ảnh xem trước của 1 trang theo bộ lọc/góc xoay hiện tại.
  Future<void> _refresh(int id) async {
    final i = _indexOf(id);
    if (i < 0) return;
    final page = state.pages[i];
    _update(id, (p) => p.copyWith(processing: true));
    try {
      final preview = await _service.renderPreview(
        page.originalPath,
        page.filter,
        page.quarterTurns,
        brightness: page.brightness,
        contrast: page.contrast,
      );
      final now = _indexOf(id);
      // Bỏ kết quả cũ nếu người dùng đã đổi bộ lọc/xoay trong lúc chờ.
      if (now < 0 ||
          state.pages[now].filter != page.filter ||
          state.pages[now].quarterTurns != page.quarterTurns ||
          state.pages[now].brightness != page.brightness ||
          state.pages[now].contrast != page.contrast ||
          state.pages[now].originalPath != page.originalPath) {
        return;
      }
      _update(id, (p) => p.copyWith(previewPath: preview, processing: false));
    } catch (_) {
      _update(id, (p) => p.copyWith(processing: false));
      state = state.copyWith(error: 'Không xử lý được ảnh trang này');
    }
  }

  void setPaper(ScanPaper paper) => state = state.copyWith(paper: paper);

  void select(int index) {
    if (index < 0 || index >= state.pages.length) return;
    state = state.copyWith(selected: index);
  }

  Future<void> setFilter(ScanFilter filter, {bool allPages = false}) async {
    final targets = allPages
        ? state.pages.map((p) => p.id).toList()
        : [if (state.current != null) state.current!.id];
    for (final id in targets) {
      _update(id, (p) => p.copyWith(filter: filter));
    }
    for (final id in targets) {
      await _refresh(id);
    }
  }

  /// Chỉnh sáng (-100..100) / tương phản (0.5..2.0) cho trang hiện tại hoặc mọi trang.
  Future<void> setAdjust(
    int brightness,
    double contrast, {
    bool allPages = false,
  }) async {
    final targets = allPages
        ? state.pages.map((p) => p.id).toList()
        : [if (state.current != null) state.current!.id];
    for (final id in targets) {
      _update(
        id,
        (p) => p.copyWith(brightness: brightness, contrast: contrast),
      );
    }
    for (final id in targets) {
      await _refresh(id);
    }
  }

  ScanPageSpec _specOf(ScanPage p) => ScanPageSpec(
    p.originalPath,
    p.filter,
    p.quarterTurns,
    brightness: p.brightness,
    contrast: p.contrast,
    signatures: p.signatures,
  );

  /// Nhận dạng chữ của trang hiện tại (chỉ di động). Trả về `null` nếu lỗi.
  Future<String?> recognizeText() async {
    final page = state.current;
    if (page == null || state.busy) return null;
    state = state.copyWith(
      status: ScanStatus.exporting,
      clearProgress: true,
      clearError: true,
    );
    try {
      final path = await _service.renderForOcr(_specOf(page));
      final text = await ref.read(ocrServiceProvider).recognize(path);
      state = state.copyWith(status: ScanStatus.idle);
      if (text.isEmpty) {
        state = state.copyWith(error: 'Không tìm thấy chữ trong trang này');
        return null;
      }
      return text;
    } on AppException catch (e) {
      state = state.copyWith(status: ScanStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
        status: ScanStatus.idle,
        error: 'Không nhận dạng được chữ',
      );
    }
    return null;
  }

  /// Lưu mọi trang thành ảnh JPG. Trả về danh sách đường dẫn.
  Future<List<String>> exportImages() async {
    if (!state.canExport) return const [];
    state = state.copyWith(
      status: ScanStatus.exporting,
      progress: 0,
      clearError: true,
    );
    try {
      final out = await _service.exportImages(
        [for (final p in state.pages) _specOf(p)],
        watermark: await _watermark(),
        onProgress: (done, total) =>
            state = state.copyWith(progress: done / total),
      );
      state = state.copyWith(status: ScanStatus.idle, clearProgress: true);
      return out;
    } on AppException catch (e) {
      state = state.copyWith(
        status: ScanStatus.idle,
        error: e.message,
        clearProgress: true,
      );
    }
    return const [];
  }

  /// Ảnh nhỏ của trang hiện tại với từng bộ lọc (để chọn bằng hình).
  Future<Map<ScanFilter, String>> filterThumbs() async {
    final page = state.current;
    if (page == null) return const {};
    final out = <ScanFilter, String>{};
    for (final f in ScanFilter.values) {
      try {
        out[f] = await _service.renderPreview(
          page.originalPath,
          f,
          page.quarterTurns,
          maxSide: 180,
        );
      } catch (_) {}
    }
    return out;
  }

  /// Ảnh trang đã xoay + lọc (bản xem trước) để đặt chữ ký. `null` nếu chưa có.
  String? signatureBase() => state.current?.previewPath;

  void setSignatures(List<SignaturePlacement> value) {
    final page = state.current;
    if (page == null) return;
    _update(page.id, (p) => p.copyWith(signatures: value));
    state = state.copyWith(clearOutput: true);
  }

  Future<void> rotate() async {
    final page = state.current;
    if (page == null) return;
    _update(
      page.id,
      (p) => p.copyWith(
        quarterTurns: (p.quarterTurns + 1) % 4,
        signatures: const [],
      ),
    );
    await _refresh(page.id);
  }

  /// Cắt lại thủ công (chỉ di động).
  Future<void> crop() async {
    final page = state.current;
    if (page == null) return;
    try {
      final path = await _service.cropManually(page.originalPath);
      if (path == null) return;
      // Ảnh mới đã đúng chiều nên bỏ góc xoay cũ.
      _update(
        page.id,
        (p) => p.copyWith(
          originalPath: path,
          quarterTurns: 0,
          signatures: const [],
        ),
      );
      await _refresh(page.id);
    } catch (_) {
      state = state.copyWith(error: 'Không cắt được ảnh');
    }
  }

  /// Ảnh nền cho màn hình bút xoá: bản gốc của trang hiện tại đã xoay đúng
  /// chiều, chưa áp bộ lọc (để thấy rõ vết cần xoá), thu nhỏ để thao tác mượt.
  Future<String?> prepareEditBase() async {
    final page = state.current;
    if (page == null) return null;
    try {
      return await _service.renderPreview(
        page.originalPath,
        ScanFilter.original,
        page.quarterTurns,
      );
    } catch (_) {
      state = state.copyWith(error: 'Không mở được ảnh để xoá');
      return null;
    }
  }

  /// Nắn 4 góc ([quad], thứ tự TL, TR, BR, BL) trên ảnh gốc độ phân giải đầy đủ.
  Future<void> applyPerspective(Quad quad) async {
    final page = state.current;
    if (page == null) return;
    _update(page.id, (p) => p.copyWith(processing: true));
    try {
      final path = await _service.warpImage(
        page.originalPath,
        page.quarterTurns,
        quad,
      );
      _update(
        page.id,
        (p) => p.copyWith(
          originalPath: path,
          quarterTurns: 0,
          signatures: const [],
        ),
      );
      await _refresh(page.id);
    } catch (_) {
      _update(page.id, (p) => p.copyWith(processing: false));
      state = state.copyWith(error: 'Không nắn được 4 góc trang');
    }
  }

  /// Xoá thử trên ảnh nền nhỏ để xem trước kết quả.
  Future<String> renderErasePreview(
    String basePath,
    List<EraseStroke> strokes,
  ) => _service.eraseImage(basePath, 0, strokes, quality: 90);

  /// Áp các nét xoá lên ảnh gốc độ phân giải đầy đủ của trang hiện tại.
  /// Ảnh mới đã đúng chiều nên góc xoay được đặt lại về 0.
  Future<void> applyErase(List<EraseStroke> strokes) async {
    final page = state.current;
    if (page == null || strokes.isEmpty) return;
    _update(page.id, (p) => p.copyWith(processing: true));
    try {
      final path = await _service.eraseImage(
        page.originalPath,
        page.quarterTurns,
        strokes,
      );
      _update(page.id, (p) => p.copyWith(originalPath: path, quarterTurns: 0));
      await _refresh(page.id);
    } catch (_) {
      _update(page.id, (p) => p.copyWith(processing: false));
      state = state.copyWith(error: 'Không xoá được vùng đã tô');
    }
  }

  /// Lưu văn bản OCR thành file .txt (UTF-8) trong thư mục của app.
  Future<String?> saveText(String text) async {
    try {
      return await _service.saveText(text);
    } catch (_) {
      state = state.copyWith(error: 'Không lưu được file văn bản');
      return null;
    }
  }

  void removeCurrent() {
    final page = state.current;
    if (page == null) return;
    final list = state.pages.where((p) => p.id != page.id).toList();
    state = state.copyWith(
      pages: list,
      selected: state.selected.clamp(0, list.isEmpty ? 0 : list.length - 1),
      clearOutput: true,
    );
  }

  /// Dùng với `ReorderableListView.onReorderItem` (newIndex đã được hiệu chỉnh).
  void reorder(int oldIndex, int newIndex) {
    final list = [...state.pages];
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    state = state.copyWith(pages: list, selected: newIndex, clearOutput: true);
  }

  /// Dấu chữ bitmap nếu đang bật và có nội dung.
  Future<WatermarkRaster?> _watermark() async =>
      state.watermarkOn ? WatermarkRaster.create(state.watermark) : null;

  void setWatermarkOn(bool value) =>
      state = state.copyWith(watermarkOn: value, clearOutput: true);

  void setWatermark(WatermarkOptions value) =>
      state = state.copyWith(watermark: value, clearOutput: true);

  Future<Uint8List> _loadFont() async =>
      (await rootBundle.load('assets/fonts/NotoSans-Regular.ttf')).buffer
          .asUint8List();

  /// Trả về đường dẫn PDF nếu xuất thành công. [searchable]: chèn lớp chữ OCR
  /// vô hình để bôi đen/tìm kiếm/sao chép được (chỉ di động).

  Future<String?> export({
    required Future<bool> Function() requestUnlock,
    bool searchable = false,
  }) async {
    if (!state.canExport) return null;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return null;
    }

    state = state.copyWith(
      status: ScanStatus.exporting,
      progress: 0,
      clearError: true,
      clearOutput: true,
    );
    try {
      final specs = [for (final p in state.pages) _specOf(p)];
      final out = await _service.exportPdf(
        specs,
        paper: state.paper,
        watermark: await _watermark(),
        ocr: searchable ? ref.read(ocrServiceProvider) : null,
        fontBytes: searchable ? await _loadFont() : null,
        onProgress: (done, total) {
          state = state.copyWith(progress: done / total);
        },
      );
      await unlock.commitUsage(decision);
      state = state.copyWith(
        status: ScanStatus.success,
        outputPath: out,
        clearProgress: true,
      );
      return out;
    } on AppException catch (e) {
      state = state.copyWith(
        status: ScanStatus.idle,
        error: e.message,
        clearProgress: true,
      );
    } catch (_) {
      state = state.copyWith(
        status: ScanStatus.idle,
        error: 'Đã xảy ra lỗi khi tạo PDF',
        clearProgress: true,
      );
    }
    return null;
  }
}
