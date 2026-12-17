import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/core/utils/watermark.dart';
import 'package:pdf_toolkit/features/scan_document/data/perspective_warp.dart';
import 'package:pdf_toolkit/features/scan_document/data/scan_image_processor.dart';

void main() {
  test('isConvexQuad nhận hình lồi, loại hình bắt chéo', () {
    expect(isConvexQuad(defaultQuad()), isTrue);
    expect(
      isConvexQuad(const [0.1, 0.1, 0.9, 0.9, 0.9, 0.1, 0.1, 0.9]),
      isFalse,
    );
  });

  test('warpPerspective: khung trùng ảnh thì giữ nguyên', () {
    final src = img.Image(width: 120, height: 80);
    for (var y = 0; y < 80; y++) {
      for (var x = 0; x < 120; x++) {
        src.setPixelRgb(x, y, x * 2, y * 3, 100);
      }
    }
    final out = warpPerspective(src, const [0, 0, 1, 0, 1, 1, 0, 1]);
    expect((out.width, out.height), (120, 80));
    for (final (x, y) in [(5, 5), (60, 40), (110, 70)]) {
      expect((out.getPixel(x, y).r - src.getPixel(x, y).r).abs(), lessThan(3));
      expect((out.getPixel(x, y).g - src.getPixel(x, y).g).abs(), lessThan(4));
    }
  });

  test('warpPerspective: tờ giấy nghiêng được nắn thẳng, 4 góc về 4 góc', () {
    // Nền xám, tờ giấy "hình thang" 4 màu ở 4 góc.
    final src = img.Image(width: 400, height: 400);
    img.fill(src, color: img.ColorRgb8(90, 90, 90));
    final quadPx = [(80.0, 60.0), (330.0, 90.0), (360.0, 330.0), (50.0, 300.0)];
    const colors = [(255, 0, 0), (0, 255, 0), (0, 0, 255), (255, 255, 0)];
    // Tô gần mỗi góc của tứ giác bằng 1 màu riêng.
    for (var i = 0; i < 4; i++) {
      final (r, g, b) = colors[i];
      final (cx, cy) = quadPx[i];
      // lùi vào trong 12px về phía tâm (200,200)
      final x = cx + (200 - cx) * 0.1;
      final y = cy + (200 - cy) * 0.1;
      img.fillCircle(
        src,
        x: x.round(),
        y: y.round(),
        radius: 26,
        color: img.ColorRgb8(r, g, b),
      );
    }
    final quad = [
      for (final (x, y) in quadPx) ...[x / 400, y / 400],
    ];
    final out = warpPerspective(src, quad);
    final w = out.width, h = out.height;
    bool near(int x, int y, (int, int, int) c) {
      final p = out.getPixel(x, y);
      return (p.r - c.$1).abs() < 70 &&
          (p.g - c.$2).abs() < 70 &&
          (p.b - c.$3).abs() < 70;
    }

    expect(near(22, 22, colors[0]), isTrue, reason: 'TL');
    expect(near(w - 22, 22, colors[1]), isTrue, reason: 'TR');
    final pb = out.getPixel(w - 22, h - 22);
    expect(
      near(w - 22, h - 22, colors[2]),
      isTrue,
      reason: "BR ${pb.r},${pb.g},${pb.b} size ${w}x$h",
    );
    expect(near(22, h - 22, colors[3]), isTrue, reason: 'BL');
  });

  test('warpFile xoay trước rồi nắn, ghi JPEG', () async {
    final dir = await Directory.systemTemp.createTemp('warp_test');
    addTearDown(() => dir.delete(recursive: true));
    final src = img.Image(width: 300, height: 200);
    img.fill(src, color: img.ColorRgb8(200, 200, 200));
    File('${dir.path}/in.jpg').writeAsBytesSync(img.encodeJpg(src));
    final out = warpFile(
      WarpRequest(
        inputPath: '${dir.path}/in.jpg',
        outputPath: '${dir.path}/out.jpg',
        quad: const [0.1, 0.1, 0.9, 0.1, 0.9, 0.9, 0.1, 0.9],
        quarterTurns: 1,
      ),
    );
    final res = img.decodeJpg(File(out).readAsBytesSync())!;
    // Sau xoay: 200x300, khung 80% => ~160x240.
    expect(res.width, closeTo(160, 2));
    expect(res.height, closeTo(240, 2));
  });

  testWidgets('stampWatermark đóng dấu lên ảnh, chỉ đổi vùng có chữ', (
    t,
  ) async {
    await t.runAsync(() async {
      final wm = await WatermarkRaster.create(
        const WatermarkOptions(
          text: 'BẢN SAO',
          opacity: 1,
          fontSize: 36,
          colorValue: 0xFF000000,
        ),
      );
      expect(wm, isNotNull);
      final base = img.Image(width: 600, height: 800);
      img.fill(base, color: img.ColorRgb8(255, 255, 255));
      final out = stampWatermark(base, wm!);
      var dark = 0;
      for (final p in out) {
        if (p.r < 200) dark++;
      }
      expect(dark, greaterThan(200));
      expect(dark, lessThan(600 * 800 ~/ 2));
      // Kiểu ở góc: chỉ 1 dấu, góc trên-trái vẫn trắng.
      final corner = stampWatermark(
        base,
        (await WatermarkRaster.create(
          const WatermarkOptions(text: 'BẢN SAO', opacity: 1, tiled: false),
        ))!,
      );
      expect(corner.getPixel(5, 5).r, 255);
    });
  });

  testWidgets('processScanImage có watermark khác ảnh không watermark', (
    t,
  ) async {
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('wm_proc');
      addTearDown(() => dir.delete(recursive: true));
      final src = img.Image(width: 600, height: 800);
      img.fill(src, color: img.ColorRgb8(255, 255, 255));
      File('${dir.path}/in.jpg').writeAsBytesSync(img.encodeJpg(src));
      final wm = await WatermarkRaster.create(
        const WatermarkOptions(
          text: 'COPY',
          opacity: 1,
          fontSize: 36,
          colorValue: 0xFF000000,
        ),
      );
      ScanProcessRequest req(String name, WatermarkRaster? w) =>
          ScanProcessRequest(
            inputPath: '${dir.path}/in.jpg',
            outputPath: '${dir.path}/$name.jpg',
            filterIndex: ScanFilter.original.index,
            quarterTurns: 0,
            maxSide: 2000,
            quality: 90,
            watermark: w,
          );
      final plain = img.decodeJpg(
        File(processScanImage(req('a', null))).readAsBytesSync(),
      )!;
      final marked = img.decodeJpg(
        File(processScanImage(req('b', wm))).readAsBytesSync(),
      )!;
      var diff = 0;
      for (var y = 0; y < 800; y += 4) {
        for (var x = 0; x < 600; x += 4) {
          if ((plain.getPixel(x, y).r - marked.getPixel(x, y).r).abs() > 40) {
            diff++;
          }
        }
      }
      expect(diff, greaterThan(20));
    });
  });
}
