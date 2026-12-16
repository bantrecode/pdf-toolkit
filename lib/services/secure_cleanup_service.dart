import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Bảo mật chạy ngầm: mỗi lần mở app, xoá toàn bộ file tạm còn sót lại
/// (ảnh quét dở, bản sao PDF đã chọn) để tài liệu không nằm lại trên máy.
/// File kết quả trong thư mục riêng của app KHÔNG bị đụng tới.
class SecureCleanupService {
  SecureCleanupService({Future<Directory> Function()? tempDir})
      : _tempDir = tempDir ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDir;

  /// Trả về số mục đã xoá. Không bao giờ ném lỗi (không được làm app khởi động hỏng).
  Future<int> wipeTemp() async {
    var removed = 0;
    try {
      final dir = await _tempDir();
      if (!await dir.exists()) return 0;
      await for (final entity in dir.list()) {
        try {
          await entity.delete(recursive: true);
          removed++;
        } catch (_) {
          // File đang bị khoá: bỏ qua, lần mở sau sẽ dọn tiếp.
        }
      }
    } catch (_) {}
    return removed;
  }
}
