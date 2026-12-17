import 'package:path/path.dart' as p;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/pdf_page_assembler.dart';

/// Tách/trích xuất trang bằng PDFium (giữ nguyên chữ, vector).
class PdfSplitService {
  PdfSplitService({Future<String> Function()? outputDir})
    : _outputDir = outputDir ?? _defaultOutputDir;

  final Future<String> Function() _outputDir;

  static Future<String> _defaultOutputDir() async =>
      (await FileUtils.outputDirectory()).path;

  /// Tạo PDF mới chỉ gồm các trang [selectedPageIndexes] (tính từ 0),
  /// giữ đúng thứ tự truyền vào. Trả về đường dẫn file kết quả.
  Future<String> split(String inputPath, List<int> selectedPageIndexes) async {
    if (selectedPageIndexes.isEmpty) {
      throw const PdfProcessException('Chưa chọn trang nào');
    }
    final base = p.basenameWithoutExtension(inputPath);
    final outPath = p.join(
      await _outputDir(),
      FileUtils.timestampedName('Split_$base'),
    );
    final source = await PdfPageAssembler.open(inputPath, 0);
    try {
      final count = source.pages.length;
      if (selectedPageIndexes.any((i) => i < 0 || i >= count)) {
        throw const PdfProcessException('Số trang được chọn không hợp lệ');
      }
      await PdfPageAssembler.write(outPath, [
        for (final i in selectedPageIndexes) source.pages[i],
      ]);
      return outPath;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không tách được file PDF');
    } finally {
      await source.dispose();
    }
  }

  /// Đọc chuỗi khoảng trang kiểu "1-3, 5" (đánh số từ 1) thành chỉ số từ 0.
  /// Ném [FormatException] nếu sai cú pháp hoặc vượt [pageCount].
  static List<int> parsePageRanges(String input, int pageCount) {
    final result = <int>[];
    final seen = <int>{};
    for (final raw in input.split(RegExp(r'[,;\s]+'))) {
      final part = raw.trim();
      if (part.isEmpty) continue;
      final m = RegExp(r'^(\d+)(?:-(\d+))?$').firstMatch(part);
      if (m == null) throw FormatException('Không hiểu "$part"');
      final from = int.parse(m.group(1)!);
      final to = m.group(2) == null ? from : int.parse(m.group(2)!);
      if (from < 1 || to < from || to > pageCount) {
        throw FormatException('Trang "$part" nằm ngoài 1-$pageCount');
      }
      for (var i = from; i <= to; i++) {
        if (seen.add(i - 1)) result.add(i - 1);
      }
    }
    if (result.isEmpty) throw const FormatException('Chưa nhập trang nào');
    return result;
  }
}
