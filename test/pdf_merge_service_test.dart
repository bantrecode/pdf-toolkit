import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_toolkit/core/errors/app_exception.dart';
import 'package:pdf_toolkit/features/merge_pdf/data/pdf_merge_service.dart';
import 'package:pdf_toolkit/features/split_pdf/data/pdf_split_service.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

void main() {
  late Directory dir;
  late PdfMergeService merge;
  late PdfSplitService split;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // pdfrx cần thư mục tạm qua path_provider; giả lập bằng thư mục hệ thống.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
    await rx.pdfrxFlutterInitialize();
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pdf_ops_test');
    merge = PdfMergeService(outputDir: () async => dir.path);
    split = PdfSplitService(outputDir: () async => dir.path);
  });
  tearDown(() => dir.delete(recursive: true));

  /// Tạo PDF nhiều trang, mỗi trang chứa đoạn chữ "<tag>-<số trang>".
  Future<String> makePdf(String tag, int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Text('$tag-$i')));
    }
    final f = File('${dir.path}/$tag.pdf');
    await f.writeAsBytes(await doc.save());
    return f.path;
  }

  Future<List<String>> pageTexts(String path) async {
    final doc = await rx.PdfDocument.openFile(path);
    try {
      return [
        for (final page in doc.pages)
          ((await page.loadText())?.fullText ?? '').trim(),
      ];
    } finally {
      await doc.dispose();
    }
  }

  test('ít hơn 2 file thì báo lỗi', () {
    expect(merge.merge(['/a.pdf']), throwsA(isA<PdfProcessException>()));
  });

  test('ghép đúng thứ tự và GIỮ chữ chọn được', () async {
    final a = await makePdf('A', 2);
    final b = await makePdf('B', 1);
    final out = await merge.merge([b, a]);
    expect(await pageTexts(out), ['B-1', 'A-1', 'A-2']);
  });

  test('file hỏng báo đúng vị trí file', () async {
    final a = await makePdf('A', 1);
    final bad = File('${dir.path}/bad.pdf')..writeAsStringSync('not a pdf');
    await expectLater(
      merge.merge([a, bad.path]),
      throwsA(
        isA<PdfCorruptedException>().having((e) => e.fileIndex, 'fileIndex', 1),
      ),
    );
  });

  test('tách trang giữ chữ và đúng thứ tự', () async {
    final a = await makePdf('A', 4);
    final out = await split.split(a, [3, 0]);
    expect(await pageTexts(out), ['A-4', 'A-1']);
  });

  test('tách với chỉ số trang ngoài phạm vi thì báo lỗi', () async {
    final a = await makePdf('A', 2);
    await expectLater(split.split(a, [5]), throwsA(isA<PdfProcessException>()));
  });
}
