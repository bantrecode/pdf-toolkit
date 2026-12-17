import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Vẽ chữ (hỗ trợ tiếng Việt có dấu, dùng font hệ thống) thành ảnh PNG trong
/// suốt, để chèn vào PDF làm watermark.
abstract final class TextImage {
  static Future<Uint8List> renderPng(
    String text, {
    double fontSize = 96,
    Color color = const Color(0x40000000),
  }) async {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = painter.width.ceil() + 16;
    final h = painter.height.ceil() + 16;
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), const Offset(8, 8));
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    painter.dispose();
    return data!.buffer.asUint8List();
  }
}
