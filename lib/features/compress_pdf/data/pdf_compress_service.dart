import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as rx;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/pdf_raster.dart';

enum CompressionLevel {
  /// Giữ nét: ~144 dpi, JPEG 85.
  low(scale: 2.0, quality: 85),

  /// Khuyên dùng: ~100 dpi, JPEG 70.
  medium(scale: 1.4, quality: 70),

  /// Nhỏ nhất: 72 dpi, JPEG 50.
  high(scale: 1.0, quality: 50);

  const CompressionLevel({required this.scale, required this.quality});
  final double scale;
  final int quality;
}

class CompressResult {
  const CompressResult({
    required this.outputPath,
    required this.originalBytes,
    required this.compressedBytes,
  });

  final String outputPath;
  final int originalBytes;
  final int compressedBytes;

  double get originalMb => originalBytes / (1024 * 1024);
  double get compressedMb => compressedBytes / (1024 * 1024);
  bool get isSmaller => compressedBytes < originalBytes;

  /// Phần trăm đã giảm (âm nếu file lớn hơn bản gốc).
  double get reducedPercent =>
      originalBytes == 0 ? 0 : (1 - compressedBytes / originalBytes) * 100;
}

/// Nén PDF bằng cách render từng trang -> JPEG -> dựng lại PDF.
/// Đánh đổi: trang trở thành ảnh nên không còn chọn/tìm được chữ.
class PdfCompressService {
  PdfCompressService({Future<String> Function()? outputDir})
    : _outputDir = outputDir ?? _defaultOutputDir;

  final Future<String> Function() _outputDir;

  static Future<String> _defaultOutputDir() async =>
      (await FileUtils.outputDirectory()).path;

  Future<CompressResult> compress(
    String inputPath,
    CompressionLevel level, {
    void Function(int currentPage, int totalPages)? onProgress,
  }) async {
    final inputFile = File(inputPath);
    final originalBytes = await inputFile.length();

    final rx.PdfDocument doc;
    try {
      doc = await rx.PdfDocument.openFile(inputPath);
    } on rx.PdfPasswordException {
      throw const PdfPasswordException(0);
    } catch (_) {
      throw const PdfCorruptedException(0);
    }

    try {
      final total = doc.pages.length;
      if (total == 0) throw const PdfCorruptedException(0);
      final out = pw.Document(compress: true);

      for (var i = 0; i < total; i++) {
        onProgress?.call(i, total);
        final page = doc.pages[i];
        final jpg = await PdfRaster.renderJpeg(
          page,
          scale: level.scale,
          quality: level.quality,
        );

        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(pw.MemoryImage(jpg), fit: pw.BoxFit.fill),
          ),
        );
      }
      onProgress?.call(total, total);

      final base = p.basenameWithoutExtension(inputPath);
      final outPath = p.join(
        await _outputDir(),
        FileUtils.timestampedName('Compressed_$base'),
      );
      await File(outPath).writeAsBytes(await out.save());
      return CompressResult(
        outputPath: outPath,
        originalBytes: originalBytes,
        compressedBytes: await File(outPath).length(),
      );
    } finally {
      await doc.dispose();
    }
  }
}
