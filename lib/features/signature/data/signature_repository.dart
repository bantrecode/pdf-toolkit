import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Một chữ ký đã lưu (PNG nền trong suốt).
class SavedSignature {
  const SavedSignature(this.path, this.modified);
  final String path;
  final DateTime modified;
}

/// Thư viện chữ ký lưu trong bộ nhớ riêng của app, dùng lại cho các lần ký sau.
class SignatureRepository {
  SignatureRepository({Future<Directory> Function()? dir})
    : _dir = dir ?? _defaultDir;

  final Future<Directory> Function() _dir;
  int _seq = 0;

  static Future<Directory> _defaultDir() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory(p.join(base.path, 'PdfToolkitSignatures'));
  }

  /// Danh sách chữ ký, mới nhất trước.
  Future<List<SavedSignature>> list() async {
    final dir = await _dir();
    if (!await dir.exists()) return const [];
    final out = <SavedSignature>[];
    await for (final e in dir.list()) {
      if (e is File && p.extension(e.path).toLowerCase() == '.png') {
        out.add(SavedSignature(e.path, await e.lastModified()));
      }
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  Future<SavedSignature> save(Uint8List png) async {
    final dir = await _dir();
    await dir.create(recursive: true);
    final name = 'sig_${DateTime.now().microsecondsSinceEpoch}_${_seq++}.png';
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(png, flush: true);
    return SavedSignature(file.path, await file.lastModified());
  }

  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
