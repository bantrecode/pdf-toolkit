import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../providers/providers.dart';
import '../../merge_pdf/data/pdf_picker_service.dart';
import '../../unlock/application/unlock_controller.dart';
import '../data/pdf_compress_service.dart';

enum CompressStatus { idle, compressing, success }

class CompressState {
  const CompressState({
    this.file,
    this.level = CompressionLevel.medium,
    this.status = CompressStatus.idle,
    this.currentPage = 0,
    this.totalPages = 0,
    this.result,
    this.error,
  });

  final PickedPdf? file;
  final CompressionLevel level;
  final CompressStatus status;
  final int currentPage;
  final int totalPages;
  final CompressResult? result;
  final String? error;

  double? get progress =>
      totalPages == 0 ? null : (currentPage / totalPages).clamp(0.0, 1.0);

  CompressState copyWith({
    PickedPdf? file,
    CompressionLevel? level,
    CompressStatus? status,
    int? currentPage,
    int? totalPages,
    CompressResult? result,
    String? error,
    bool clearError = false,
    bool clearResult = false,
  }) =>
      CompressState(
        file: file ?? this.file,
        level: level ?? this.level,
        status: status ?? this.status,
        currentPage: currentPage ?? this.currentPage,
        totalPages: totalPages ?? this.totalPages,
        result: clearResult ? null : (result ?? this.result),
        error: clearError ? null : (error ?? this.error),
      );
}

final compressPdfControllerProvider =
    NotifierProvider.autoDispose<CompressPdfController, CompressState>(
        CompressPdfController.new);

class CompressPdfController extends Notifier<CompressState> {
  final PdfPickerService _picker = PdfPickerService();

  @override
  CompressState build() {
    ref.onDispose(_picker.deleteTempCopies);
    return const CompressState();
  }

  Future<void> pickFile() async {
    final picked = await _picker.pickPdf();
    if (picked == null) return;
    state = CompressState(file: picked, level: state.level);
  }

  void setLevel(CompressionLevel level) => state = state.copyWith(
      level: level, status: CompressStatus.idle, clearResult: true,
      clearError: true);

  Future<void> compress({required Future<bool> Function() requestUnlock}) async {
    final file = state.file;
    if (file == null || state.status == CompressStatus.compressing) return;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return;
    }

    state = state.copyWith(
        status: CompressStatus.compressing,
        currentPage: 0,
        totalPages: 0,
        clearError: true,
        clearResult: true);
    try {
      final result =
          await ref.read(pdfCompressServiceProvider).compress(
                file.path,
                state.level,
                onProgress: (cur, total) =>
                    state = state.copyWith(currentPage: cur, totalPages: total),
              );
      await unlock.commitUsage(decision);
      state = state.copyWith(status: CompressStatus.success, result: result);
    } on AppException catch (e) {
      state = state.copyWith(status: CompressStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
          status: CompressStatus.idle, error: 'Đã xảy ra lỗi khi nén file');
    }
  }
}
