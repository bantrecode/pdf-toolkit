import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/signature_placement.dart';
import '../../../core/utils/text_image.dart';
import '../../../providers/providers.dart';
import '../../merge_pdf/data/pdf_picker_service.dart';
import '../../unlock/application/unlock_controller.dart';

enum ToolStatus { idle, working, success }

class PdfToolsState {
  const PdfToolsState({
    this.file,
    this.pageCount = 0,
    this.status = ToolStatus.idle,
    this.progress,
    this.outputPaths = const [],
    this.text,
    this.title,
    this.error,
  });

  final PickedPdf? file;

  /// Số trang của file đã chọn (0 nếu chưa đọc được).
  final int pageCount;
  final ToolStatus status;
  final double? progress;

  /// File kết quả (1 PDF, hoặc nhiều ảnh JPG).
  final List<String> outputPaths;
  final String? text;
  final String? title;
  final String? error;

  bool get busy => status == ToolStatus.working;

  PdfToolsState copyWith({
    PickedPdf? file,
    int? pageCount,
    ToolStatus? status,
    double? progress,
    List<String>? outputPaths,
    String? text,
    String? title,
    String? error,
    bool clearResult = false,
    bool clearProgress = false,
    bool clearError = false,
  }) => PdfToolsState(
    file: file ?? this.file,
    pageCount: pageCount ?? this.pageCount,
    status: status ?? this.status,
    progress: clearProgress ? null : (progress ?? this.progress),
    outputPaths: clearResult ? const [] : (outputPaths ?? this.outputPaths),
    text: clearResult ? null : (text ?? this.text),
    title: clearResult ? null : (title ?? this.title),
    error: clearError ? null : (error ?? this.error),
  );
}

final pdfToolsControllerProvider =
    NotifierProvider.autoDispose<PdfToolsController, PdfToolsState>(
      PdfToolsController.new,
    );

class PdfToolsController extends Notifier<PdfToolsState> {
  final PdfPickerService _picker = PdfPickerService();

  @override
  PdfToolsState build() {
    ref.onDispose(_picker.deleteTempCopies);
    return const PdfToolsState();
  }

  Future<void> pickFile() async {
    final picked = await _picker.pickPdf();
    if (picked == null) return;
    state = PdfToolsState(file: picked);
    try {
      final n = await ref.read(pdfToolsServiceProvider).pageCount(picked.path);
      state = state.copyWith(pageCount: n);
    } catch (_) {
      state = state.copyWith(error: 'Không đọc được số trang của PDF');
    }
  }

  /// Ảnh trang [index] (từ 0) để đặt chữ ký. `null` nếu lỗi.
  Future<String?> renderPage(int index) async {
    final file = state.file;
    if (file == null) return null;
    try {
      return await ref
          .read(pdfToolsServiceProvider)
          .renderPage(file.path, index);
    } on AppException catch (e) {
      state = state.copyWith(error: e.message);
    } catch (_) {
      state = state.copyWith(error: 'Không mở được trang để ký');
    }
    return null;
  }

  Future<void> sign({
    required Map<int, List<SignaturePlacement>> byPage,
    required Future<bool> Function() requestUnlock,
  }) => _run(requestUnlock, 'Đã ký và lưu PDF mới', (file) async {
    final out = await ref
        .read(pdfToolsServiceProvider)
        .sign(
          file.path,
          byPage,
          onProgress: (d, t) => state = state.copyWith(progress: d / t),
        );
    return state.copyWith(
      status: ToolStatus.success,
      outputPaths: [out],
      clearProgress: true,
    );
  });

  Future<void> toImages({required Future<bool> Function() requestUnlock}) =>
      _run(requestUnlock, 'Đã lưu ảnh các trang', (file) async {
        final paths = await ref
            .read(pdfToolsServiceProvider)
            .toImages(
              file.path,
              onProgress: (d, t) => state = state.copyWith(progress: d / t),
            );
        return state.copyWith(
          status: ToolStatus.success,
          outputPaths: paths,
          clearProgress: true,
        );
      });

  Future<void> extractText({required Future<bool> Function() requestUnlock}) =>
      _run(requestUnlock, 'Văn bản trong PDF', (file) async {
        final text = await ref
            .read(pdfToolsServiceProvider)
            .extractText(file.path);
        if (text.isEmpty) {
          throw const AppException(
            'PDF này không có chữ (có thể là ảnh chụp/quét). '
            'Hãy dùng "Trích văn bản" ở màn hình Quét tài liệu.',
          );
        }
        return state.copyWith(status: ToolStatus.success, text: text);
      });

  Future<void> stamp({
    required String watermark,
    required bool pageNumbers,
    required Future<bool> Function() requestUnlock,
  }) => _run(requestUnlock, 'Đã chèn watermark / số trang', (file) async {
    final text = watermark.trim();
    final png = text.isEmpty ? null : await TextImage.renderPng(text);
    final out = await ref
        .read(pdfToolsServiceProvider)
        .stamp(
          file.path,
          watermarkPng: png,
          pageNumbers: pageNumbers,
          onProgress: (d, t) => state = state.copyWith(progress: d / t),
        );
    return state.copyWith(
      status: ToolStatus.success,
      outputPaths: [out],
      clearProgress: true,
    );
  });

  Future<void> _run(
    Future<bool> Function() requestUnlock,
    String title,
    Future<PdfToolsState> Function(PickedPdf file) action,
  ) async {
    final file = state.file;
    if (file == null || state.busy) return;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return;
    }

    state = state.copyWith(
      status: ToolStatus.working,
      progress: 0,
      clearResult: true,
      clearError: true,
    );
    try {
      final result = await action(file);
      await unlock.commitUsage(decision);
      state = result.copyWith(title: title);
    } on AppException catch (e) {
      state = state.copyWith(
        status: ToolStatus.idle,
        error: e.message,
        clearProgress: true,
      );
    } catch (_) {
      state = state.copyWith(
        status: ToolStatus.idle,
        error: 'Đã xảy ra lỗi, vui lòng thử lại',
        clearProgress: true,
      );
    }
  }
}
