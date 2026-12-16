import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/platform_support.dart';

/// Nhận dạng chữ trong ảnh (OCR) hoàn toàn trên máy, không gửi ảnh lên mạng.
/// ML Kit chỉ có trên Android/iOS.
class OcrService {
  static bool get isSupported => PlatformSupport.supportsCameraAndCrop;

  Future<String> recognize(String imagePath) async {
    if (!isSupported) {
      throw const AppException('Trích xuất văn bản chỉ có trên điện thoại');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(imagePath));
      return result.text.trim();
    } catch (_) {
      throw const AppException('Không nhận dạng được chữ trong ảnh');
    } finally {
      await recognizer.close();
    }
  }
}
