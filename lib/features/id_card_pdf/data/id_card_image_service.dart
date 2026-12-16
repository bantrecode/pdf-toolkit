import 'package:file_picker/file_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/platform_support.dart';

/// Chụp/chọn ảnh thẻ.
/// - Di động: camera/thư viện rồi mở màn hình cắt theo tỷ lệ thẻ (85.6 : 54).
/// - Desktop (Windows/macOS): chọn file ảnh; không có màn hình cắt nên khi xuất
///   PDF ảnh được tự cắt giữa theo đúng tỷ lệ thẻ.
class IdCardImageService {
  IdCardImageService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Trả về đường dẫn ảnh, hoặc `null` nếu người dùng huỷ.
  Future<String?> pickAndCrop(ImageSource source) async {
    if (!PlatformSupport.supportsCameraAndCrop) return _pickFromDisk();

    final picked = await _picker.pickImage(source: source, imageQuality: 95);
    if (picked == null) return null;

    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      aspectRatio: const CropAspectRatio(ratioX: 85.6, ratioY: 54),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Cắt sát viền thẻ',
          lockAspectRatio: true,
          initAspectRatio: CropAspectRatioPreset.original,
        ),
        IOSUiSettings(
          title: 'Cắt sát viền thẻ',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );
    return cropped?.path;
  }

  Future<String?> _pickFromDisk() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'bmp'],
    );
    return file?.path;
  }
}
