import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

import '../../../core/errors/app_exception.dart';
import '../../../providers/providers.dart';
import '../../merge_pdf/data/pdf_picker_service.dart';
import '../../pdf_tools/data/pdf_tools_service.dart';
import '../../unlock/application/unlock_controller.dart';

enum OrganizeStatus { idle, loading, saving, success }

class OrganizeState {
  const OrganizeState({
    this.file,
    this.document,
    this.pages = const [],
    this.status = OrganizeStatus.idle,
    this.outputPath,
    this.error,
  });

  final PickedPdf? file;
  final rx.PdfDocument? document;
  final List<PageEdit> pages;
  final OrganizeStatus status;
  final String? outputPath;
  final String? error;

  bool get busy =>
      status == OrganizeStatus.loading || status == OrganizeStatus.saving;

  OrganizeState copyWith({
    PickedPdf? file,
    rx.PdfDocument? document,
    List<PageEdit>? pages,
    OrganizeStatus? status,
    String? outputPath,
    String? error,
    bool clearError = false,
    bool clearOutput = false,
  }) => OrganizeState(
    file: file ?? this.file,
    document: document ?? this.document,
    pages: pages ?? this.pages,
    status: status ?? this.status,
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

final organizePdfControllerProvider =
    NotifierProvider.autoDispose<OrganizePdfController, OrganizeState>(
      OrganizePdfController.new,
    );

class OrganizePdfController extends Notifier<OrganizeState> {
  final PdfPickerService _picker = PdfPickerService();

  @override
  OrganizeState build() {
    ref.onDispose(() {
      state.document?.dispose();
      _picker.deleteTempCopies();
    });
    return const OrganizeState();
  }

  Future<void> pickFile() async {
    final picked = await _picker.pickPdf();
    if (picked == null) return;
    state = state.copyWith(status: OrganizeStatus.loading, clearError: true);
    try {
      final doc = await rx.PdfDocument.openFile(picked.path);
      final old = state.document;
      state = OrganizeState(
        file: picked,
        document: doc,
        pages: [for (var i = 0; i < doc.pages.length; i++) PageEdit(i)],
      );
      await old?.dispose();
    } on rx.PdfPasswordException {
      state = state.copyWith(
        status: OrganizeStatus.idle,
        error: '${picked.name}: ${const PdfPasswordException(null).message}',
      );
    } catch (_) {
      state = state.copyWith(
        status: OrganizeStatus.idle,
        error: '${picked.name}: ${const PdfCorruptedException(null).message}',
      );
    }
  }

  void _setPages(List<PageEdit> pages) => state = state.copyWith(
    pages: pages,
    status: OrganizeStatus.idle,
    clearOutput: true,
    clearError: true,
  );

  void rotate(int index) {
    final list = [...state.pages];
    list[index] = list[index].rotated();
    _setPages(list);
  }

  void remove(int index) {
    if (state.pages.length <= 1) return;
    _setPages([...state.pages]..removeAt(index));
  }

  /// Dùng với `ReorderableListView.onReorderItem` (newIndex đã được hiệu chỉnh).
  void reorder(int oldIndex, int newIndex) {
    final list = [...state.pages];
    list.insert(newIndex, list.removeAt(oldIndex));
    _setPages(list);
  }

  Future<void> save({required Future<bool> Function() requestUnlock}) async {
    final file = state.file;
    if (file == null || state.pages.isEmpty || state.busy) return;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return;
    }

    state = state.copyWith(
      status: OrganizeStatus.saving,
      clearError: true,
      clearOutput: true,
    );
    try {
      final out = await ref
          .read(pdfToolsServiceProvider)
          .organize(file.path, state.pages);
      await unlock.commitUsage(decision);
      state = state.copyWith(status: OrganizeStatus.success, outputPath: out);
    } on AppException catch (e) {
      state = state.copyWith(status: OrganizeStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
        status: OrganizeStatus.idle,
        error: 'Đã xảy ra lỗi khi lưu file',
      );
    }
  }
}
