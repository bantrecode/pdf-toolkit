import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

import '../../../core/errors/app_exception.dart';
import '../../../providers/providers.dart';
import '../../merge_pdf/data/pdf_picker_service.dart';
import '../../unlock/application/unlock_controller.dart';
import '../data/pdf_split_service.dart';

enum SplitStatus { idle, loading, splitting, success }

class SplitState {
  const SplitState({
    this.file,
    this.document,
    this.selected = const {},
    this.status = SplitStatus.idle,
    this.outputPath,
    this.error,
  });

  final PickedPdf? file;
  final rx.PdfDocument? document;
  final Set<int> selected; // chỉ số trang từ 0
  final SplitStatus status;
  final String? outputPath;
  final String? error;

  int get pageCount => document?.pages.length ?? 0;

  SplitState copyWith({
    PickedPdf? file,
    rx.PdfDocument? document,
    Set<int>? selected,
    SplitStatus? status,
    String? outputPath,
    String? error,
    bool clearError = false,
    bool clearOutput = false,
  }) => SplitState(
    file: file ?? this.file,
    document: document ?? this.document,
    selected: selected ?? this.selected,
    status: status ?? this.status,
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

final splitPdfControllerProvider =
    NotifierProvider.autoDispose<SplitPdfController, SplitState>(
      SplitPdfController.new,
    );

class SplitPdfController extends Notifier<SplitState> {
  final PdfPickerService _picker = PdfPickerService();

  @override
  SplitState build() {
    ref.onDispose(() {
      state.document?.dispose();
      _picker.deleteTempCopies();
    });
    return const SplitState();
  }

  Future<void> pickFile() async {
    final picked = await _picker.pickPdf();
    if (picked == null) return;
    state = state.copyWith(status: SplitStatus.loading, clearError: true);
    try {
      final doc = await rx.PdfDocument.openFile(picked.path);
      final old = state.document;
      state = SplitState(file: picked, document: doc);
      await old?.dispose();
    } on rx.PdfPasswordException {
      state = state.copyWith(
        status: SplitStatus.idle,
        error: '${picked.name}: ${const PdfPasswordException(null).message}',
      );
    } catch (_) {
      state = state.copyWith(
        status: SplitStatus.idle,
        error: '${picked.name}: ${const PdfCorruptedException(null).message}',
      );
    }
  }

  void toggle(int index) {
    final next = {...state.selected};
    if (!next.remove(index)) next.add(index);
    state = state.copyWith(
      selected: next,
      clearError: true,
      clearOutput: true,
      status: SplitStatus.idle,
    );
  }

  void selectAll() => state = state.copyWith(
    selected: {for (var i = 0; i < state.pageCount; i++) i},
    clearOutput: true,
    status: SplitStatus.idle,
  );

  void clearSelection() => state = state.copyWith(
    selected: const {},
    clearOutput: true,
    status: SplitStatus.idle,
  );

  /// Chọn nhanh theo chuỗi như "1-3, 5". Trả về `false` nếu sai cú pháp.
  bool applyRange(String text) {
    try {
      final idx = PdfSplitService.parsePageRanges(text, state.pageCount);
      state = state.copyWith(
        selected: idx.toSet(),
        clearError: true,
        clearOutput: true,
        status: SplitStatus.idle,
      );
      return true;
    } on FormatException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }

  Future<void> split({required Future<bool> Function() requestUnlock}) async {
    final file = state.file;
    if (file == null || state.selected.isEmpty) return;
    if (state.status == SplitStatus.splitting) return;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return;
    }

    state = state.copyWith(
      status: SplitStatus.splitting,
      clearError: true,
      clearOutput: true,
    );
    try {
      final pages = state.selected.toList()..sort();
      final out = await ref
          .read(pdfSplitServiceProvider)
          .split(file.path, pages);
      await unlock.commitUsage(decision);
      state = state.copyWith(status: SplitStatus.success, outputPath: out);
    } on AppException catch (e) {
      state = state.copyWith(status: SplitStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
        status: SplitStatus.idle,
        error: 'Đã xảy ra lỗi khi tách file',
      );
    }
  }
}
