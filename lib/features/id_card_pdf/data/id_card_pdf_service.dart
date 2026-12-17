import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/watermark.dart';

/// Ghép mặt trước/sau của thẻ CCCD vào 1 trang A4 dọc, đúng kích thước thật
/// 85.6 x 54 mm, căn giữa để in ra dùng ngay.
class IdCardPdfService {
  IdCardPdfService({Future<String> Function()? outputDir})
    : _outputDir = outputDir ?? _defaultOutputDir;

  final Future<String> Function() _outputDir;

  static Future<String> _defaultOutputDir() async =>
      (await FileUtils.outputDirectory()).path;

  static const double cardWidthMm = 85.6;
  static const double cardHeightMm = 54;
  static const double gapMm = 15;

  /// ~300 dpi cho kích thước thẻ in ra: sắc nét mà file vẫn nhỏ (< 2 MB).
  static const int _pxWidth = 1011;
  static const int _pxHeight = 638;

  Future<String> create({
    required String frontImagePath,
    required String backImagePath,
    bool softBorder = false,
    WatermarkOptions? watermark,
  }) async {
    final Uint8List front;
    final Uint8List back;
    try {
      front = await compute(_prepare, frontImagePath);
      back = await compute(_prepare, backImagePath);
    } catch (_) {
      throw const PdfProcessException('Không đọc được ảnh, vui lòng chọn lại');
    }

    const mm = PdfPageFormat.mm;
    // Dấu chữ được vẽ đè lên từng mặt thẻ để bản photo/cắt ghép vẫn mang dấu.
    final stamp = watermark == null
        ? null
        : await WatermarkStamp.create(watermark);
    pw.Widget card(Uint8List bytes) => pw.Container(
      width: cardWidthMm * mm,
      height: cardHeightMm * mm,
      decoration: softBorder
          ? pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
            )
          : null,
      child: pw.Stack(
        fit: pw.StackFit.expand,
        children: [
          pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.fill),
          if (stamp != null) stamp.overlay(cardWidthMm * mm, cardHeightMm * mm),
        ],
      ),
    );

    final doc = pw.Document(compress: true);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              card(front),
              pw.SizedBox(height: gapMm * mm),
              card(back),
            ],
          ),
        ),
      ),
    );

    final outPath = p.join(
      await _outputDir(),
      FileUtils.timestampedName('CCCD_A4'),
    );
    await File(outPath).writeAsBytes(await doc.save());
    return outPath;
  }
}

/// Đọc ảnh, xoay theo EXIF, cắt giữa theo tỷ lệ thẻ rồi thu về ~300 dpi (JPEG).
Uint8List _prepare(String path) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) throw const FormatException('Ảnh không hợp lệ');
  var image = img.bakeOrientation(decoded);

  const target = IdCardPdfService.cardWidthMm / IdCardPdfService.cardHeightMm;
  final ratio = image.width / image.height;
  if ((ratio - target).abs() > 0.01) {
    final int w;
    final int h;
    if (ratio > target) {
      h = image.height;
      w = (h * target).round();
    } else {
      w = image.width;
      h = (w / target).round();
    }
    image = img.copyCrop(
      image,
      x: (image.width - w) ~/ 2,
      y: (image.height - h) ~/ 2,
      width: w,
      height: h,
    );
  }
  if (image.width > IdCardPdfService._pxWidth) {
    image = img.copyResize(
      image,
      width: IdCardPdfService._pxWidth,
      height: IdCardPdfService._pxHeight,
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 88));
}
