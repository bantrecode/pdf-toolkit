import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/platform_support.dart';

/// Một dòng chữ nhận dạng được, toạ độ chuẩn hoá 0..1 theo kích thước ảnh
/// (gốc trên-trái) để dùng lại cho ảnh cùng tỷ lệ ở độ phân giải khác.
class OcrLine {
  const OcrLine(this.text, this.left, this.top, this.width, this.height);
  final String text;
  final double left;
  final double top;
  final double width;
  final double height;
}

class OcrResult {
  const OcrResult(this.text, this.lines);
  final String text;
  final List<OcrLine> lines;
}

/// Nhận dạng chữ trong ảnh (OCR) hoàn toàn trên máy, không gửi ảnh lên mạng.
/// ML Kit chỉ có trên Android/iOS. Mô hình Latin đọc được tiếng Việt có dấu
/// và tiếng Anh.
class OcrService {
  static bool get isSupported => PlatformSupport.supportsCameraAndCrop;

  Future<String> recognize(String imagePath) async =>
      (await recognizeDetailed(imagePath, 1, 1)).text;

  /// [imageWidth]/[imageHeight]: kích thước pixel của ảnh để chuẩn hoá toạ độ.
  Future<OcrResult> recognizeDetailed(
    String imagePath,
    int imageWidth,
    int imageHeight,
  ) async {
    if (!isSupported) {
      throw const AppException('Trích xuất văn bản chỉ có trên điện thoại');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final lines = <OcrLine>[
        for (final block in result.blocks)
          for (final line in block.lines)
            if (line.text.trim().isNotEmpty)
              OcrLine(
                line.text,
                line.boundingBox.left / imageWidth,
                line.boundingBox.top / imageHeight,
                line.boundingBox.width / imageWidth,
                line.boundingBox.height / imageHeight,
              ),
      ];
      return OcrResult(result.text.trim(), lines);
    } catch (_) {
      throw const AppException('Không nhận dạng được chữ trong ảnh');
    } finally {
      await recognizer.close();
    }
  }
}
