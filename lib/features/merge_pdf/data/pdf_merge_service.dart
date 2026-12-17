import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart' as rx;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/pdf_page_assembler.dart';

/// Ghép nhiều PDF hoàn toàn offline bằng PDFium, giữ nguyên chữ và vector.
/// Chạy được trên Android, iOS, Windows, macOS. Không phụ thuộc UI/quảng cáo.
class PdfMergeService {
  PdfMergeService({Future<String> Function()? outputDir})
    : _outputDir = outputDir ?? _defaultOutputDir;

  final Future<String> Function() _outputDir;

  static Future<String> _defaultOutputDir() async =>
      (await FileUtils.outputDirectory()).path;

  /// Ghép theo đúng thứ tự [filePaths]; trả về đường dẫn file kết quả.
  ///
  /// Ném [PdfPasswordException] / [PdfCorruptedException] (kèm vị trí file lỗi)
  /// hoặc [PdfProcessException] với lỗi khác.
  Future<String> merge(List<String> filePaths) async {
    if (filePaths.length < 2) {
      throw const PdfProcessException('Cần ít nhất 2 file để ghép');
    }
    final outPath = p.join(
      await _outputDir(),
      FileUtils.timestampedName('merged'),
    );
    final sources = <rx.PdfDocument>[];
    try {
      for (var i = 0; i < filePaths.length; i++) {
        sources.add(await PdfPageAssembler.open(filePaths[i], i));
      }
      await PdfPageAssembler.write(outPath, [
        for (final d in sources) ...d.pages,
      ]);
      return outPath;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không ghép được file PDF');
    } finally {
      for (final d in sources) {
        await d.dispose();
      }
    }
  }
}
