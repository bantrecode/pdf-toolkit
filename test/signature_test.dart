import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/core/utils/signature_placement.dart';
import 'package:pdf_toolkit/features/signature/data/signature_ink.dart';
import 'package:pdf_toolkit/features/signature/data/signature_repository.dart';

InkStroke line(double x0, double y0, double x1, double y1, {int dt = 10}) {
  final s = InkStroke(colorValue: 0xFF0033CC, baseWidth: 4);
  for (var i = 0; i <= 20; i++) {
    final f = i / 20;
    s.points.add(InkPoint(x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, i * dt));
  }
  return s;
}

void main() {
  group('cắt khoảng trắng', () {
    test('cropTransparent cắt sát nét chữ ký', () {
      final im = img.Image(width: 100, height: 80, numChannels: 4);
      img.fillRect(
        im,
        x1: 30,
        y1: 20,
        x2: 49,
        y2: 39,
        color: img.ColorRgba8(0, 0, 0, 255),
      );
      final c = cropTransparent(im)!;
      expect((c.width, c.height), (20, 20));
      final padded = cropTransparent(im, padding: 5)!;
      expect((padded.width, padded.height), (30, 30));
    });

    test('ảnh trống trả về null', () {
      expect(
        cropTransparent(img.Image(width: 10, height: 10, numChannels: 4)),
        isNull,
      );
      expect(
        renderInkPng(
          const InkRenderRequest(strokes: [], width: 50, height: 50),
        ),
        isNull,
      );
    });

    test('renderInkPng: PNG trong suốt, cắt sát viền, đúng màu mực', () {
      final png = renderInkPng(
        InkRenderRequest(
          strokes: [InkRenderRequest.pack(line(100, 60, 160, 90))],
          width: 300,
          height: 200,
          padding: 3,
        ),
      )!;
      final out = img.decodePng(png)!;
      expect(out.hasAlpha, isTrue);
      // Nét dài ~60x30 logic -> ~120x60 px (scale 2) cộng viền, không phải 600x400.
      expect(out.width, inInclusiveRange(110, 150));
      expect(out.height, inInclusiveRange(55, 90));
      expect(out.getPixel(0, 0).a, 0); // góc trong suốt
      var blue = false;
      for (final px in out) {
        if (px.a == 255 && px.b > 150 && px.r < 60) blue = true;
      }
      expect(blue, isTrue);
    });
  });

  test('vuốt nhanh nét mảnh hơn vuốt chậm', () {
    final slow = inkSamples(line(0, 0, 100, 0, dt: 40));
    final fast = inkSamples(line(0, 0, 100, 0, dt: 2));
    double avg(List<InkSample> s) =>
        s.map((e) => e.width).reduce((a, b) => a + b) / s.length;
    expect(avg(fast), lessThan(avg(slow)));
  });

  group('thư viện chữ ký', () {
    late Directory dir;
    late SignatureRepository repo;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('sig_repo_');
      repo = SignatureRepository(dir: () async => Directory('${dir.path}/s'));
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('lưu nhiều chữ ký, liệt kê, xoá', () async {
      expect(await repo.list(), isEmpty);
      final a = await repo.save(Uint8List.fromList([1, 2, 3]));
      final b = await repo.save(Uint8List.fromList([4, 5, 6]));
      expect(a.path, isNot(b.path));
      expect((await repo.list()).length, 2);
      await repo.delete(a.path);
      final left = await repo.list();
      expect(left.single.path, b.path);
      await repo.delete(a.path); // xoá lại không lỗi
    });
  });

  group('quy đổi toạ độ', () {
    test('màn hình -> chuẩn hoá -> pixel ảnh gốc', () {
      // Trang hiển thị 360x480, chữ ký rộng 120 đặt ở (180, 360).
      final p = placementFromScreen(
        path: 'x.png',
        aspect: 0.5,
        center: const Offset(180, 360),
        screenWidth: 120,
        box: const Size(360, 480),
      );
      expect(p.cx, closeTo(0.5, 1e-9));
      expect(p.cy, closeTo(0.75, 1e-9));
      expect(p.width, closeTo(1 / 3, 1e-9));
      // Ảnh gốc 2400x3200 -> cùng vị trí tương đối.
      final px = placementToPixels(p, const Size(2400, 3200));
      expect(px.center, const Offset(1200, 2400));
      expect(px.width, closeTo(800, 1e-6));
      expect(px.height, closeTo(400, 1e-6));
    });

    test('toạ độ bị kẹp trong trang', () {
      final p = placementFromScreen(
        path: 'x.png',
        aspect: 1,
        center: const Offset(-50, 900),
        screenWidth: 5000,
        box: const Size(100, 100),
      );
      expect(p.cx, 0);
      expect(p.cy, 1);
      expect(p.width, 1);
    });

    test('stampSignatures đóng đúng vị trí và giữ nền trong suốt', () {
      final sig = img.Image(width: 40, height: 20, numChannels: 4);
      img.fillRect(
        sig,
        x1: 0,
        y1: 0,
        x2: 39,
        y2: 19,
        color: img.ColorRgba8(0, 0, 0, 255),
      );
      final raster = SignatureRaster(
        Uint8List.fromList(img.encodePng(sig)),
        const SignaturePlacement(
          path: 'x',
          aspect: 0.5,
          cx: 0.5,
          cy: 0.75,
          width: 0.4,
        ),
      );
      final page = img.Image(width: 500, height: 400)
        ..clear(img.ColorRgb8(255, 255, 255));
      final out = stampSignatures(page, [raster]);
      // Tâm (250, 300), rộng 200 cao 100.
      expect(out.getPixel(250, 300).r, lessThan(10));
      expect(out.getPixel(160, 270).r, lessThan(10));
      expect(out.getPixel(250, 100).r, 255);
      expect(out.getPixel(20, 380).r, 255);
    });

    test('xoay 90° đổi hướng chữ ký', () {
      final sig = img.Image(width: 40, height: 10, numChannels: 4);
      img.fillRect(
        sig,
        x1: 0,
        y1: 0,
        x2: 39,
        y2: 9,
        color: img.ColorRgba8(0, 0, 0, 255),
      );
      final page = img.Image(width: 300, height: 300)
        ..clear(img.ColorRgb8(255, 255, 255));
      final out = stampSignatures(page, [
        SignatureRaster(
          Uint8List.fromList(img.encodePng(sig)),
          const SignaturePlacement(
            path: 'x',
            aspect: 0.25,
            width: 0.4,
            rotation: 3.141592653589793 / 2,
          ),
        ),
      ]);
      expect(out.getPixel(150, 100).r, lessThan(10)); // dựng đứng
      expect(out.getPixel(70, 150).r, 255); // không còn nằm ngang
    });
  });
}
