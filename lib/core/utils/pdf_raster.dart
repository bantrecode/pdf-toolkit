import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart' as rx;

import '../errors/app_exception.dart';

/// Render 1 trang PDF thành JPEG (PDFium), mã hoá JPEG chạy trong isolate.
abstract final class PdfRaster {
  static const int defaultMaxPixelSide = 3000;

  static Future<Uint8List> renderJpeg(
    rx.PdfPage page, {
    required double scale,
    required int quality,
    int maxPixelSide = defaultMaxPixelSide,
  }) async {
    final s = math.min(scale, maxPixelSide / math.max(page.width, page.height));
    final w = (page.width * s).round();
    final h = (page.height * s).round();
    final raw = await page.render(
      width: w,
      height: h,
      fullWidth: w.toDouble(),
      fullHeight: h.toDouble(),
      backgroundColor: 0xFFFFFFFF,
    );
    if (raw == null) {
      throw const PdfProcessException('Không render được trang');
    }
    try {
      return await compute(
        _encodeJpeg,
        _EncodeArgs(
          Uint8List.fromList(raw.pixels),
          raw.width,
          raw.height,
          quality,
        ),
      );
    } finally {
      raw.dispose();
    }
  }
}

class _EncodeArgs {
  const _EncodeArgs(this.bgra, this.width, this.height, this.quality);
  final Uint8List bgra;
  final int width;
  final int height;
  final int quality;
}

Uint8List _encodeJpeg(_EncodeArgs a) {
  final image = img.Image.fromBytes(
    width: a.width,
    height: a.height,
    bytes: a.bgra.buffer,
    order: img.ChannelOrder.bgra,
    numChannels: 4,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: a.quality));
}
