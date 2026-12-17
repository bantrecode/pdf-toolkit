import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../providers/providers.dart';
import '../data/pdf_picker_service.dart';
import '../../unlock/application/unlock_controller.dart';

class PdfItem {
  const PdfItem({required this.path, required this.name, required this.size});
  final String path;
  final String name;
  final int size;
}

enum MergeStatus { idle, merging, success }

class MergeState {
  const MergeState({
    this.files = const [],
    this.status = MergeStatus.idle,
    this.outputPath,
    this.error,
  });

  final List<PdfItem> files;
  final MergeStatus status;
  final String? outputPath;
  final String? error;

  bool get canMerge => files.length >= 2 && status != MergeStatus.merging;

  MergeState copyWith({
    List<PdfItem>? files,
    MergeStatus? status,
    String? outputPath,
    String? error,
    bool clearError = false,
    bool clearOutput = false,
  }) => MergeState(
    files: files ?? this.files,
    status: status ?? this.status,
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

final mergePdfControllerProvider =
    NotifierProvider.autoDispose<MergePdfController, MergeState>(
      MergePdfController.new,
    );

class MergePdfController extends Notifier<MergeState> {
  final PdfPickerService _picker = PdfPickerService();

  @override
  MergeState build() {
    ref.onDispose(_picker.deleteTempCopies); // dọn bản sao tạm khi rời màn hình
    return const MergeState();
  }

  Future<void> pickFiles() async {
    final picked = await _picker.pickPdfs();
    if (picked.isEmpty) return;
    final existing = state.files.map((f) => f.path).toSet();
    final added = [
      for (final f in picked)
        if (!existing.contains(f.path))
          PdfItem(path: f.path, name: f.name, size: f.size),
    ];
    state = state.copyWith(
      files: [...state.files, ...added],
      status: MergeStatus.idle,
      clearError: true,
      clearOutput: true,
    );
  }

  void removeAt(int index) {
    final list = [...state.files]..removeAt(index);
    state = state.copyWith(
      files: list,
      clearError: true,
      clearOutput: true,
      status: MergeStatus.idle,
    );
  }

  void reorder(int oldIndex, int newIndex) {
    final list = [...state.files];
    // newIndex đã được ReorderableListView.onReorderItem điều chỉnh sẵn.
    list.insert(newIndex, list.removeAt(oldIndex));
    state = state.copyWith(
      files: list,
      clearOutput: true,
      status: MergeStatus.idle,
    );
  }

  /// Kiểm tra quyền rồi ghép. [requestUnlock] do UI cung cấp: hiện hộp thoại
  /// mời xem quảng cáo và trả về `true` nếu đã mở khóa thành công.
  Future<void> merge({required Future<bool> Function() requestUnlock}) async {
    if (!state.canMerge) return;
    final unlock = ref.read(unlockControllerProvider);

    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return;
    }

    state = state.copyWith(
      status: MergeStatus.merging,
      clearError: true,
      clearOutput: true,
    );
    try {
      final out = await ref
          .read(pdfMergeServiceProvider)
          .merge(state.files.map((f) => f.path).toList());
      await unlock.commitUsage(decision); // chỉ trừ lượt khi ghép thành công
      state = state.copyWith(status: MergeStatus.success, outputPath: out);
    } on PdfPasswordException catch (e) {
      state = state.copyWith(
        status: MergeStatus.idle,
        error: _withName(e.message, e.fileIndex),
      );
    } on PdfCorruptedException catch (e) {
      state = state.copyWith(
        status: MergeStatus.idle,
        error: _withName(e.message, e.fileIndex),
      );
    } on AppException catch (e) {
      state = state.copyWith(status: MergeStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
        status: MergeStatus.idle,
        error: 'Đã xảy ra lỗi khi ghép file',
      );
    }
  }

  String _withName(String message, int? index) {
    if (index == null || index >= state.files.length) return message;
    return '${state.files[index].name}: $message';
  }
}
