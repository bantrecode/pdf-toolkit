import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/watermark.dart';
import '../../../providers/providers.dart';
import '../../unlock/application/unlock_controller.dart';

enum CardSide { front, back }

enum IdCardStatus { idle, exporting, success }

class IdCardState {
  const IdCardState({
    this.frontPath,
    this.backPath,
    this.softBorder = true,
    this.watermarkOn = false,
    this.watermark = const WatermarkOptions(),
    this.status = IdCardStatus.idle,
    this.outputPath,
    this.error,
  });

  final String? frontPath;
  final String? backPath;
  final bool softBorder;
  final bool watermarkOn;
  final WatermarkOptions watermark;
  final IdCardStatus status;
  final String? outputPath;
  final String? error;

  bool get canExport =>
      frontPath != null && backPath != null && status != IdCardStatus.exporting;

  IdCardState copyWith({
    String? frontPath,
    String? backPath,
    bool? softBorder,
    bool? watermarkOn,
    WatermarkOptions? watermark,
    IdCardStatus? status,
    String? outputPath,
    String? error,
    bool clearError = false,
    bool clearOutput = false,
  }) => IdCardState(
    frontPath: frontPath ?? this.frontPath,
    backPath: backPath ?? this.backPath,
    softBorder: softBorder ?? this.softBorder,
    watermarkOn: watermarkOn ?? this.watermarkOn,
    watermark: watermark ?? this.watermark,
    status: status ?? this.status,
    outputPath: clearOutput ? null : (outputPath ?? this.outputPath),
    error: clearError ? null : (error ?? this.error),
  );
}

final idCardControllerProvider =
    NotifierProvider.autoDispose<IdCardController, IdCardState>(
      IdCardController.new,
    );

class IdCardController extends Notifier<IdCardState> {
  @override
  IdCardState build() => const IdCardState();

  Future<void> pickImage(CardSide side, ImageSource source) async {
    try {
      final path = await ref
          .read(idCardImageServiceProvider)
          .pickAndCrop(source);
      if (path == null) return;
      state = side == CardSide.front
          ? state.copyWith(
              frontPath: path,
              clearError: true,
              clearOutput: true,
              status: IdCardStatus.idle,
            )
          : state.copyWith(
              backPath: path,
              clearError: true,
              clearOutput: true,
              status: IdCardStatus.idle,
            );
    } catch (_) {
      state = state.copyWith(error: 'Không lấy được ảnh, vui lòng thử lại');
    }
  }

  /// Nhận ảnh đã chụp bằng khung hướng dẫn (đã cắt đúng tỷ lệ thẻ).
  void setCaptured({String? front, String? back}) => state = state.copyWith(
    frontPath: front,
    backPath: back,
    clearError: true,
    clearOutput: true,
    status: IdCardStatus.idle,
  );

  void setWatermarkOn(bool value) => state = state.copyWith(
    watermarkOn: value,
    clearOutput: true,
    status: IdCardStatus.idle,
  );

  void setWatermark(WatermarkOptions value) => state = state.copyWith(
    watermark: value,
    clearOutput: true,
    status: IdCardStatus.idle,
  );

  void setSoftBorder(bool value) => state = state.copyWith(
    softBorder: value,
    clearOutput: true,
    status: IdCardStatus.idle,
  );

  /// Trả về đường dẫn PDF nếu xuất thành công (để UI mở màn hình xem trước).
  Future<String?> export({
    required Future<bool> Function() requestUnlock,
  }) async {
    final front = state.frontPath;
    final back = state.backPath;
    if (front == null || back == null || !state.canExport) return null;

    final unlock = ref.read(unlockControllerProvider);
    final gate = await unlock.acquire(requestUnlock);
    final decision = gate.decision;
    if (decision == null) {
      if (gate.error != null) state = state.copyWith(error: gate.error);
      return null;
    }

    state = state.copyWith(
      status: IdCardStatus.exporting,
      clearError: true,
      clearOutput: true,
    );
    try {
      final out = await ref
          .read(idCardPdfServiceProvider)
          .create(
            frontImagePath: front,
            backImagePath: back,
            softBorder: state.softBorder,
            watermark: state.watermarkOn && !state.watermark.isEmpty
                ? state.watermark
                : null,
          );
      await unlock.commitUsage(decision);
      state = state.copyWith(status: IdCardStatus.success, outputPath: out);
      return out;
    } on AppException catch (e) {
      state = state.copyWith(status: IdCardStatus.idle, error: e.message);
    } catch (_) {
      state = state.copyWith(
        status: IdCardStatus.idle,
        error: 'Đã xảy ra lỗi khi tạo PDF',
      );
    }
    return null;
  }
}
