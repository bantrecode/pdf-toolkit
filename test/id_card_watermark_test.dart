import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/core/utils/watermark.dart';
import 'package:pdf_toolkit/features/id_card_pdf/data/id_card_frame_cropper.dart';
import 'package:pdf_toolkit/features/id_card_pdf/data/id_card_pdf_service.dart';

void main() {
  test('cardFrameRect đúng tỷ lệ thẻ và nằm trong màn hình', () {
    final f = cardFrameRect(400, 800);
    expect(f.width / f.height, closeTo(idCardAspect, 1e-6));
    expect(f.left, greaterThanOrEqualTo(0));
    expect(f.left + f.width, lessThanOrEqualTo(400));
    expect(f.top, greaterThanOrEqualTo(0));
    expect(f.top + f.height, lessThanOrEqualTo(800));
  });

  test('frameToImageRect: ảnh cùng tỷ lệ màn hình thì ánh xạ tuyến tính', () {
    final frame = cardFrameRect(400, 800);
    final r = frameToImageRect(
      viewW: 400,
      viewH: 800,
      imageW: 2000,
      imageH: 4000,
      frame: frame,
    );
    expect(r.x, (frame.left * 5).round());
    expect(r.w, (frame.width * 5).round());
    expect(r.w / r.h, closeTo(idCardAspect, 0.01));
  });

  test('frameToImageRect: ảnh cao hơn màn hình (bị cắt trên/dưới)', () {
    final frame = cardFrameRect(400, 800);
    // ảnh 3:5 vs màn hình 1:2 -> scale theo chiều rộng, thừa chiều cao.
    final r = frameToImageRect(
      viewW: 400,
      viewH: 800,
      imageW: 1200,
      imageH: 2000,
      frame: frame,
    );
    expect(r.x + r.w, lessThanOrEqualTo(1200));
    expect(r.y + r.h, lessThanOrEqualTo(2000));
    expect(r.w / r.h, closeTo(idCardAspect, 0.02));
  });

  test('cropCardToFrame cắt ảnh thật ra đúng tỷ lệ thẻ', () async {
    final dir = await Directory.systemTemp.createTemp('crop_test');
    addTearDown(() => dir.delete(recursive: true));
    final src = img.Image(width: 1500, height: 2000);
    img.fill(src, color: img.ColorRgb8(10, 120, 200));
    File('${dir.path}/in.jpg').writeAsBytesSync(img.encodeJpg(src));
    final out = cropCardToFrame(
      CardCropRequest(
        inputPath: '${dir.path}/in.jpg',
        outputPath: '${dir.path}/out.jpg',
        viewW: 360,
        viewH: 640,
      ),
    );
    final res = img.decodeJpg(File(out).readAsBytesSync())!;
    expect(res.width / res.height, closeTo(idCardAspect, 0.02));
  });

  group('watermarkCenters', () {
    test('kiểu ở góc: đúng 1 dấu, nằm trong vùng', () {
      final c = watermarkCenters(
        width: 243,
        height: 153,
        tileW: 100,
        tileH: 14,
        tiled: false,
      );
      expect(c, hasLength(1));
      expect(c.single.x, lessThan(243));
      expect(c.single.y, lessThan(153));
    });

    test('kiểu lặp: phủ toàn vùng và có giới hạn số dấu', () {
      final c = watermarkCenters(
        width: 243,
        height: 153,
        tileW: 100,
        tileH: 14,
        tiled: true,
      );
      expect(c.length, greaterThan(4));
      expect(c.any((p) => p.x > 243 / 2), isTrue);
      final huge = watermarkCenters(
        width: 5000,
        height: 5000,
        tileW: 1,
        tileH: 1,
        tiled: true,
      );
      expect(huge.length, lessThanOrEqualTo(400));
    });
  });

  testWidgets('IdCardPdfService tạo PDF có watermark', (tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('idcard_wm');
      addTearDown(() => dir.delete(recursive: true));
      String jpg(String n) {
        final i = img.Image(width: 1200, height: 757);
        img.fill(i, color: img.ColorRgb8(220, 220, 220));
        return (File(
          '${dir.path}/$n',
        )..writeAsBytesSync(img.encodeJpg(i))).path;
      }

      final svc = IdCardPdfService(outputDir: () async => dir.path);
      final plain = await svc.create(
        frontImagePath: jpg('f.jpg'),
        backImagePath: jpg('b.jpg'),
      );
      final plainSize = File(plain).lengthSync();
      await Future<void>.delayed(const Duration(seconds: 1, milliseconds: 100));
      final marked = await svc.create(
        frontImagePath: jpg('f.jpg'),
        backImagePath: jpg('b.jpg'),
        watermark: const WatermarkOptions(text: 'CHỈ DÙNG ĐỂ ĐỐI CHIẾU'),
      );
      // Tên file theo giây nên 2 lần tạo liền nhau ghi đè nhau: đo ngay.
      final a = plainSize;
      final b = File(marked).lengthSync();
      expect(
        String.fromCharCodes(File(marked).readAsBytesSync().take(5)),
        '%PDF-',
      );
      expect(b, greaterThan(a));
    });
  });
}
