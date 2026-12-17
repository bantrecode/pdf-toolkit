import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// File PDF đã sẵn sàng dưới dạng đường dẫn cục bộ thật.
class PickedPdf {
  const PickedPdf({required this.path, required this.name, required this.size});
  final String path;
  final String name;
  final int size;
}

/// Chọn nhiều PDF. Trên Android file_picker trả về content:// URI nên file
/// được sao chép (dạng stream, không nạp cả file vào RAM) vào thư mục tạm
/// để code native đọc được bằng đường dẫn thật.
class PdfPickerService {
  final List<String> _tempCopies = [];
  int _counter = 0;

  Future<List<PickedPdf>> pickPdfs() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return [for (final f in picked) await _materialize(f)];
  }

  /// Chọn 1 file PDF; `null` nếu người dùng huỷ.
  Future<PickedPdf?> pickPdf() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return f == null ? null : _materialize(f);
  }

  Future<PickedPdf> _materialize(PlatformFile f) async {
    var path = f.path;
    if (path == null) {
      final tmp = await getTemporaryDirectory();
      final dir = Directory(p.join(tmp.path, 'pdf_picks'));
      await dir.create(recursive: true);
      path = p.join(
        dir.path,
        '${DateTime.now().microsecondsSinceEpoch}_'
        '${_counter++}.pdf',
      );
      final sink = File(path).openWrite();
      try {
        await sink.addStream(f.readAsByteStream());
      } finally {
        await sink.close();
      }
      _tempCopies.add(path);
    }
    final size = f.lengthSync() ?? await File(path).length();
    return PickedPdf(path: path, name: f.name, size: size);
  }

  /// Xóa các bản sao tạm do service này tạo ra.
  Future<void> deleteTempCopies() async {
    for (final path in _tempCopies) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    _tempCopies.clear();
  }
}
