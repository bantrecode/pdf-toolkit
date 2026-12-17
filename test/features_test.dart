import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_toolkit/features/id_card_pdf/data/id_card_pdf_service.dart';
import 'package:pdf_toolkit/features/split_pdf/data/pdf_split_service.dart';

void main() {
  group('parsePageRanges', () {
    test('khoảng và trang lẻ, bỏ trùng, giữ thứ tự nhập', () {
      expect(PdfSplitService.parsePageRanges('1-3, 5', 10), [0, 1, 2, 4]);
      expect(PdfSplitService.parsePageRanges('5, 2-3, 3', 10), [4, 1, 2]);
    });

    test('sai cú pháp hoặc vượt số trang thì ném FormatException', () {
      for (final bad in ['abc', '0', '3-1', '1-11', '', '1--2']) {
        expect(
          () => PdfSplitService.parsePageRanges(bad, 10),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });

  test('IdCardPdfService tạo PDF A4 < 2MB từ ảnh lệch tỷ lệ', () async {
    final dir = await Directory.systemTemp.createTemp('idcard_test');
    addTearDown(() => dir.delete(recursive: true));

    String makeJpg(String name, int w, int h) {
      final image = img.Image(width: w, height: h);
      img.fill(image, color: img.ColorRgb8(200, 120, 60));
      final f = File('${dir.path}/$name')
        ..writeAsBytesSync(img.encodeJpg(image, quality: 95));
      return f.path;
    }

    final svc = IdCardPdfService(outputDir: () async => dir.path);
    final out = await svc.create(
      frontImagePath: makeJpg('f.jpg', 3000, 2000),
      backImagePath: makeJpg('b.jpg', 1200, 1600),
      softBorder: true,
    );
    final bytes = File(out).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, lessThan(2 * 1024 * 1024));
  });
}
