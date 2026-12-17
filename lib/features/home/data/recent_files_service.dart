import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';

/// Một tài liệu đã xuất trong thư mục của app.
class RecentFile {
  const RecentFile(this.path, this.size, this.modified);
  final String path;
  final int size;
  final DateTime modified;

  String get name => p.basename(path);
}

/// Liệt kê / đổi tên / xoá các file PDF kết quả của app.
class RecentFilesService {
  RecentFilesService({Future<Directory> Function()? dir})
    : _dir = dir ?? FileUtils.outputDirectory;

  final Future<Directory> Function() _dir;

  /// PDF trong thư mục kết quả, mới nhất trước. [limit] = 0 là không giới hạn.
  Future<List<RecentFile>> list({int limit = 0}) async {
    final dir = await _dir();
    if (!await dir.exists()) return const [];
    final out = <RecentFile>[];
    await for (final e in dir.list()) {
      if (e is File && p.extension(e.path).toLowerCase() == '.pdf') {
        final stat = await e.stat();
        out.add(RecentFile(e.path, stat.size, stat.modified));
      }
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return limit > 0 && out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Đổi tên (giữ đuôi .pdf). Trả về đường dẫn mới.
  Future<String> rename(String path, String newName) async {
    var base = newName.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (base.toLowerCase().endsWith('.pdf')) {
      base = base.substring(0, base.length - 4);
    }
    if (base.isEmpty) throw const AppException('Tên file không hợp lệ');
    final target = p.join(p.dirname(path), '$base.pdf');
    if (target == path) return path;
    if (await File(target).exists()) {
      throw const AppException('Đã có file trùng tên');
    }
    await File(path).rename(target);
    return target;
  }

  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
