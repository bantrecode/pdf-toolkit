import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract final class FileUtils {
  /// Thư mục lưu file kết quả của app (nằm trong bộ nhớ riêng của app).
  static Future<Directory> outputDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'PdfToolkit'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Tên file đầu ra dạng `prefix_yyyyMMdd_HHmmss.pdf`.
  static String timestampedName(String prefix, [DateTime? now]) {
    final t = now ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${prefix}_${t.year}${two(t.month)}${two(t.day)}_'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}.pdf';
  }

  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
