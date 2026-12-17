import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/services/secure_cleanup_service.dart';

void main() {
  test('wipeTemp xoá file và thư mục con, giữ lại thư mục gốc', () async {
    final dir = await Directory.systemTemp.createTemp('wipe_test');
    addTearDown(() => dir.delete(recursive: true));
    File('${dir.path}/a.jpg').writeAsStringSync('x');
    Directory('${dir.path}/scan_work').createSync();
    File('${dir.path}/scan_work/b.jpg').writeAsStringSync('y');

    final removed = await SecureCleanupService(tempDir: () async => dir)
        .wipeTemp();

    expect(removed, 2);
    expect(dir.existsSync(), isTrue);
    expect(dir.listSync(), isEmpty);
  });

  test('thư mục không tồn tại thì trả về 0, không ném lỗi', () async {
    final missing = Directory('${Directory.systemTemp.path}/no_such_dir_xyz');
    expect(
      await SecureCleanupService(tempDir: () async => missing).wipeTemp(),
      0,
    );
  });
}
