import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/features/scan_document/data/ocr_service.dart';
import 'package:pdf_toolkit/features/scan_document/data/scan_eraser.dart';
import 'package:pdf_toolkit/features/scan_document/data/scan_image_processor.dart';

img.Image _paper(int w, int h) {
  // Giấy hơi ngả vàng, tối dần sang phải (bóng đổ).
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final shade = 250 - (x * 30 ~/ w);
      image.setPixelRgb(x, y, shade, shade - 4, shade - 14);
    }
  }
  return image;
}

int _lum(img.Pixel p) => (p.r * 0.299 + p.g * 0.587 + p.b * 0.114).round();

void main() {
  test('Bút xoá lấp vết mực bằng màu giấy xung quanh, giữ nguyên chỗ khác', () {
    final image = _paper(400, 300);
    // Vết mực viết tay: nét đen dày chạy chéo.
    for (var t = 0; t < 200; t++) {
      img.fillCircle(
        image,
        x: 100 + t,
        y: 80 + t ~/ 2,
        radius: 4,
        color: img.ColorRgb8(20, 20, 60),
      );
    }
    // Chữ in cạnh đó (không được xoá, cũng không được làm bẩn màu lấp).
    img.fillRect(
      image,
      x1: 100,
      y1: 200,
      x2: 300,
      y2: 212,
      color: img.ColorRgb8(0, 0, 0),
    );

    final before = image.clone();
    final out = eraseStrokes(image, [
      EraseStroke([100 / 400, 80 / 300, 300 / 400, 180 / 300], 8 / 400),
    ]);

    // Giữa vết mực giờ sáng như giấy quanh đó.
    for (final t in [20, 80, 150]) {
      final p = out.getPixel(100 + t, 80 + t ~/ 2);
      final ref = before.getPixel(100 + t, 70 + t ~/ 2 - 20);
      expect(_lum(p), greaterThan(205), reason: 'tại t=$t');
      expect((_lum(p) - _lum(ref)).abs(), lessThan(14), reason: 'tại t=$t');
    }
    // Chữ in không bị đụng, vùng xa không đổi.
    expect(_lum(out.getPixel(200, 206)), 0);
    expect(out.getPixel(10, 10).r, before.getPixel(10, 10).r);
    expect(out.getPixel(390, 290).g, before.getPixel(390, 290).g);
  });

  test('Chấm 1 điểm cũng xoá được và mép không để lại viền tối', () {
    final image = _paper(200, 200);
    img.fillCircle(
      image,
      x: 100,
      y: 100,
      radius: 5,
      color: img.ColorRgb8(0, 0, 0),
    );
    final out = eraseStrokes(image, [
      const EraseStroke([0.5, 0.5], 9 / 200),
    ]);
    for (var y = 85; y <= 115; y++) {
      for (var x = 85; x <= 115; x++) {
        expect(_lum(out.getPixel(x, y)), greaterThan(200), reason: '($x,$y)');
      }
    }
  });

  test('eraseFile xoay rồi xoá và ghi JPEG', () async {
    final dir = await Directory.systemTemp.createTemp('erase_test');
    addTearDown(() => dir.delete(recursive: true));
    final src = _paper(300, 200);
    img.fillCircle(src, x: 60, y: 40, radius: 6, color: img.ColorRgb8(0, 0, 0));
    File('${dir.path}/in.jpg').writeAsBytesSync(img.encodeJpg(src));
    // Sau khi xoay 90° (chiều kim đồng hồ) điểm (60,40) sang (200-40, 60).
    final out = eraseFile(
      EraseRequest(
        inputPath: '${dir.path}/in.jpg',
        outputPath: '${dir.path}/out.jpg',
        quarterTurns: 1,
        strokes: [
          const EraseStroke([160 / 200, 60 / 300], 12 / 200),
        ],
      ),
    );
    final res = img.decodeJpg(File(out).readAsBytesSync())!;
    expect((res.width, res.height), (200, 300));
    expect(_lum(res.getPixel(160, 60)), greaterThan(200));
  });

  test(
    'PDF tìm kiếm được có lớp chữ vô hình (3 Tr) với font Unicode',
    () async {
      final dir = await Directory.systemTemp.createTemp('ocr_pdf_test');
      addTearDown(() => dir.delete(recursive: true));
      final page = _paper(600, 800);
      File('${dir.path}/p.jpg').writeAsBytesSync(img.encodeJpg(page));
      final font = File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();

      Future<String> build(String name, List<List<OcrLine>>? layers) =>
          buildScanPdf(
            ScanPdfRequest(
              imagePaths: ['${dir.path}/p.jpg'],
              outputPath: '${dir.path}/$name.pdf',
              textLayers: layers,
              fontBytes: layers == null ? null : Uint8List.fromList(font),
            ),
          );

      final plain = await build('plain', null);
      final ocr = await build('ocr', [
        const [
          OcrLine('Cộng hòa xã hội chủ nghĩa Việt Nam', 0.1, 0.1, 0.8, 0.05),
          OcrLine('Hello world', 0.1, 0.2, 0.3, 0.04),
        ],
      ]);

      String content(String path) {
        final bytes = File(path).readAsBytesSync();
        final buf = StringBuffer(String.fromCharCodes(bytes));
        // Giải nén các stream FlateDecode để tìm toán tử vẽ chữ.
        final text = String.fromCharCodes(bytes);
        for (final m in RegExp(r'stream\r?\n').allMatches(text)) {
          final end = text.indexOf('endstream', m.end);
          if (end < 0) continue;
          try {
            buf.write(
              String.fromCharCodes(
                ZLibDecoder().convert(bytes.sublist(m.end, end)),
              ),
            );
          } catch (_) {}
        }
        return buf.toString();
      }

      expect(content(plain), isNot(contains(' 3 Tr')));
      expect(content(ocr), contains('3 Tr'));
      expect(File(ocr).lengthSync(), greaterThan(File(plain).lengthSync()));
    },
  );
}
