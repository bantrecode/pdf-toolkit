import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/features/scan_document/data/document_scan_service.dart';
import 'package:pdf_toolkit/features/scan_document/data/scan_image_processor.dart';
import 'package:pdfrx/pdfrx.dart' as rx;

/// Giấy trắng có bóng đổ (tối dần sang phải) và một dòng chữ đen.
img.Image _shadowedPage() {
  final im = img.Image(width: 400, height: 300, numChannels: 3);
  for (var y = 0; y < 300; y++) {
    for (var x = 0; x < 400; x++) {
      final shade = 235 - (x * 90 ~/ 400); // 235 -> 145
      im.setPixelRgb(x, y, shade, shade, shade);
    }
  }
  for (var y = 140; y < 150; y++) {
    for (var x = 50; x < 350; x++) {
      im.setPixelRgb(x, y, 20, 20, 20);
    }
  }
  return im;
}

void main() {
  late Directory tmp;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
    await rx.pdfrxFlutterInitialize();
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('scan_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('blackWhite làm giấy có bóng đổ thành trắng, chữ vẫn đen', () {
    final out = applyScanFilter(_shadowedPage(), ScanFilter.blackWhite);
    // Nền ở vùng bóng tối vẫn phải trắng.
    expect(out.getPixel(380, 50).r, 255);
    expect(out.getPixel(20, 50).r, 255);
    // Chữ vẫn đen.
    expect(out.getPixel(200, 145).r, 0);
  });

  test('enhanced làm sáng nền giấy', () {
    final out = applyScanFilter(_shadowedPage(), ScanFilter.enhanced);
    expect(out.getPixel(380, 50).r, greaterThan(230));
  });

  test('xoay 1/4 vòng đổi chiều ảnh', () {
    final input = File('${tmp.path}/in.jpg')
      ..writeAsBytesSync(img.encodeJpg(_shadowedPage()));
    processScanImage(
      ScanProcessRequest(
        inputPath: input.path,
        outputPath: '${tmp.path}/out.jpg',
        filterIndex: ScanFilter.original.index,
        quarterTurns: 1,
        maxSide: 1000,
        quality: 80,
      ),
    );
    final out = img.decodeJpg(File('${tmp.path}/out.jpg').readAsBytesSync())!;
    expect(out.width, 300);
    expect(out.height, 400);
  });

  test('exportPdf tạo PDF đúng số trang', () async {
    final a = File('${tmp.path}/a.jpg')
      ..writeAsBytesSync(img.encodeJpg(_shadowedPage()));
    final b = File('${tmp.path}/b.jpg')
      ..writeAsBytesSync(img.encodeJpg(_shadowedPage()));
    final service = DocumentScanService(
      workDir: Directory('${tmp.path}/work'),
      outputDir: Directory('${tmp.path}/out'),
    );
    final path = await service.exportPdf([
      ScanPageSpec(a.path, ScanFilter.enhanced, 0),
      ScanPageSpec(b.path, ScanFilter.blackWhite, 1),
    ]);
    final bytes = File(path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    final doc = await rx.PdfDocument.openFile(path);
    expect(doc.pages.length, 2);
    await doc.dispose();
  });
}
