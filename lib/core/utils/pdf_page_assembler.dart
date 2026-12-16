import 'dart:io';

import 'package:pdfrx/pdfrx.dart' as rx;

import '../errors/app_exception.dart';

/// Ghép/trích xuất trang bằng PDFium (qua pdfrx) trên mọi nền tảng.
/// Trang được sao chép nguyên vẹn nên giữ được chữ và vector.
abstract final class PdfPageAssembler {
  /// Mở PDF; ném [PdfPasswordException] / [PdfCorruptedException] kèm [index].
  static Future<rx.PdfDocument> open(String path, int index) async {
    try {
      final doc = await rx.PdfDocument.openFile(path);
      if (doc.pages.isEmpty) {
        await doc.dispose();
        throw PdfCorruptedException(index);
      }
      return doc;
    } on rx.PdfPasswordException {
      throw PdfPasswordException(index);
    } on AppException {
      rethrow;
    } catch (_) {
      throw PdfCorruptedException(index);
    }
  }

  /// Tạo file [outputPath] từ danh sách (nguồn, chỉ số trang). Trang được
  /// lấy đúng thứ tự [pick] trả về. Các nguồn phải còn mở khi gọi hàm này.
  static Future<void> write(
    String outputPath,
    List<rx.PdfPage> pages,
  ) async {
    final out = await rx.PdfDocument.createNew(
        sourceName: outputPath.split(RegExp(r'[\\/]')).last);
    try {
      out.pages = pages;
      final bytes = await out.encodePdf();
      await File(outputPath).writeAsBytes(bytes, flush: true);
    } finally {
      await out.dispose();
    }
  }
}
