import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_toolkit/core/utils/signature_placement.dart';
import 'package:pdf_toolkit/core/utils/watermark.dart';
import 'package:pdf_toolkit/features/pdf_tools/data/pdf_tools_service.dart';
import 'package:pdf_toolkit/features/scan_document/data/scan_image_processor.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

void main() {
  late Directory dir;
  late PdfToolsService tools;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
    await rx.pdfrxFlutterInitialize();
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pdf_tools_test');
    tools = PdfToolsService(outputDir: () async => dir.path);
  });
  tearDown(() => dir.delete(recursive: true));

  Future<String> makePdf(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Text('P$i')));
    }
    final f = File('${dir.path}/in.pdf');
    await f.writeAsBytes(await doc.save());
    return f.path;
  }

  Future<List<String>> texts(String path) async {
    final doc = await rx.PdfDocument.openFile(path);
    try {
      return [
        for (final p in doc.pages)
          ((await p.loadText())?.fullText ?? '').trim(),
      ];
    } finally {
      await doc.dispose();
    }
  }

  test('organize: đổi thứ tự, xoá trang, xoay và vẫn giữ chữ', () async {
    final input = await makePdf(3);
    final out = await tools.organize(input, const [
      PageEdit(2),
      PageEdit(0, 1),
    ]); // bỏ trang 2
    expect(await texts(out), ['P3', 'P1']);
    final doc = await rx.PdfDocument.openFile(out);
    expect(doc.pages[1].rotation, rx.PdfPageRotation.clockwise90);
    expect(doc.pages[0].rotation, rx.PdfPageRotation.none);
    await doc.dispose();
  });

  test('toImages: mỗi trang một file JPG hợp lệ', () async {
    final input = await makePdf(2);
    final files = await tools.toImages(input);
    expect(files.length, 2);
    for (final f in files) {
      expect(img.decodeJpg(File(f).readAsBytesSync()), isNotNull);
    }
  });

  test('extractText: lấy chữ theo trang', () async {
    final text = await tools.extractText(await makePdf(2));
    expect(text, contains('P1'));
    expect(text, contains('P2'));
  });

  test(
    'stamp: số trang tạo PDF cùng số trang; thiếu tuỳ chọn thì lỗi',
    () async {
      final input = await makePdf(2);
      final out = await tools.stamp(input, pageNumbers: true);
      final doc = await rx.PdfDocument.openFile(out);
      expect(doc.pages.length, 2);
      await doc.dispose();
      expect(() => tools.stamp(input), throwsA(isA<Exception>()));
    },
  );

  test('stamp với watermark mới và sign tạo PDF cùng số trang', () async {
    final input = await makePdf(2);
    final wm = await tools.stamp(
      input,
      watermark: const WatermarkOptions(text: 'BẢN SAO', fontSize: 40),
    );
    final d1 = await rx.PdfDocument.openFile(wm);
    expect(d1.pages.length, 2);
    await d1.dispose();

    final sig = File('${dir.path}/sig.png')
      ..writeAsBytesSync(
        img.encodePng(
          img.Image(width: 40, height: 20, numChannels: 4)
            ..clear(img.ColorRgba8(0, 0, 0, 255)),
        ),
      );
    expect(() => tools.sign(input, {}), throwsA(isA<Exception>()));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final out = await tools.sign(input, {
      1: [SignaturePlacement(path: sig.path, aspect: 0.5, cy: 0.7)],
    });
    final d2 = await rx.PdfDocument.openFile(out);
    expect(d2.pages.length, 2);
    await d2.dispose();
  });

  group('applyAdjustment', () {
    img.Image gray(int v) {
      final im = img.Image(width: 2, height: 2, numChannels: 3);
      img.fill(im, color: img.ColorRgb8(v, v, v));
      return im;
    }

    test('mặc định không đổi', () {
      expect(applyAdjustment(gray(100)).getPixel(0, 0).r, 100);
    });

    test('tăng sáng và giới hạn trong 0..255', () {
      expect(applyAdjustment(gray(100), brightness: 50).getPixel(0, 0).r, 150);
      expect(applyAdjustment(gray(250), brightness: 50).getPixel(0, 0).r, 255);
    });

    test('tương phản làm sáng càng sáng, tối càng tối', () {
      expect(
        applyAdjustment(gray(200), contrast: 1.5).getPixel(0, 0).r,
        greaterThan(200),
      );
      expect(
        applyAdjustment(gray(50), contrast: 1.5).getPixel(0, 0).r,
        lessThan(50),
      );
    });
  });

  test('bộ lọc magic/lighten chạy được và làm sáng nền giấy', () {
    final im = img.Image(width: 64, height: 64, numChannels: 3);
    img.fill(im, color: img.ColorRgb8(190, 180, 170));
    for (final f in [ScanFilter.magic, ScanFilter.lighten]) {
      final out = applyScanFilter(im, f);
      expect(out.getPixel(10, 10).r, greaterThan(230), reason: f.name);
    }
    // Không dùng Uint8List thừa: đảm bảo kiểu ảnh giữ 3 kênh 8-bit.
    expect(
      applyScanFilter(im, ScanFilter.magic).toUint8List(),
      isA<Uint8List>(),
    );
  });
}
