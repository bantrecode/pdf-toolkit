import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;

import 'text_image.dart';

/// Cấu hình đóng dấu chữ (watermark) chống giả mạo.
class WatermarkOptions {
  const WatermarkOptions({
    this.text = 'BẢN SAO',
    this.colorValue = 0xFFD32F2F,
    this.opacity = 0.35,
    this.fontSize = 12,
    this.angleDeg = 45,
    this.tiled = true,
  });

  /// Nội dung chữ.
  final String text;

  /// Màu chữ (ARGB, alpha bị bỏ qua vì dùng [opacity]).
  final int colorValue;

  /// Độ đậm 0.05 .. 1.
  final double opacity;

  /// Cỡ chữ theo điểm PDF (1pt = 1/72 inch).
  final double fontSize;

  /// Góc xoay (độ), dương = xoay ngược chiều kim đồng hồ (chữ chạy chéo lên).
  final double angleDeg;

  /// `true`: lặp so le kín toàn vùng. `false`: một dấu ở góc dưới phải.
  final bool tiled;

  bool get isEmpty => text.trim().isEmpty;

  WatermarkOptions copyWith({
    String? text,
    int? colorValue,
    double? opacity,
    double? fontSize,
    double? angleDeg,
    bool? tiled,
  }) => WatermarkOptions(
    text: text ?? this.text,
    colorValue: colorValue ?? this.colorValue,
    opacity: opacity ?? this.opacity,
    fontSize: fontSize ?? this.fontSize,
    angleDeg: angleDeg ?? this.angleDeg,
    tiled: tiled ?? this.tiled,
  );
}

/// Tâm các dấu cần vẽ trong vùng [width] x [height] (toạ độ từ góc trên trái).
///
/// [tileW]/[tileH] là kích thước 1 dấu (chưa xoay). Kiểu lặp: các hàng so le
/// nửa bước, bước ngang ~1.5 lần bề rộng, bước dọc ~2.2 lần chiều cao, và lấn
/// ra ngoài mép một ô để dấu xoay chéo vẫn phủ kín góc.
List<({double x, double y})> watermarkCenters({
  required double width,
  required double height,
  required double tileW,
  required double tileH,
  required bool tiled,
}) {
  if (!tiled) {
    final r = math.max(tileW, tileH) / 2;
    return [(x: width - r - 4, y: height - r - 4)];
  }
  final stepX = tileW * 1.5;
  final stepY = tileH * 2.2;
  final out = <({double x, double y})>[];
  var row = 0;
  for (var y = -stepY / 2; y < height + stepY; y += stepY, row++) {
    final shift = row.isOdd ? stepX / 2 : 0.0;
    for (var x = -stepX + shift; x < width + stepX; x += stepX) {
      out.add((x: x, y: y));
      if (out.length >= 400) return out; // chặn cấu hình quá nhỏ
    }
  }
  return out;
}

/// Dấu chữ đã vẽ sẵn thành ảnh PNG trong suốt, dùng lại cho nhiều vùng/trang.
class WatermarkStamp {
  WatermarkStamp._(this._options, this._image, this._w, this._h);

  /// Hệ số siêu mẫu: vẽ chữ to gấp 4 lần rồi thu nhỏ khi chèn để nét hơn.
  static const double _scale = 4;

  final WatermarkOptions _options;
  final pw.MemoryImage _image;
  final double _w;
  final double _h;

  /// `null` nếu chữ trống.
  static Future<WatermarkStamp?> create(WatermarkOptions options) async {
    if (options.isEmpty) return null;
    final color = Color(options.colorValue)
        .withValues(alpha: options.opacity.clamp(0.05, 1.0).toDouble());
    final png = await TextImage.renderPng(
      options.text.trim(),
      fontSize: options.fontSize * _scale,
      color: color,
    );
    final image = pw.MemoryImage(png);
    return WatermarkStamp._(
      options,
      image,
      (image.width ?? 1) / _scale,
      (image.height ?? 1) / _scale,
    );
  }

  /// Lớp phủ kích thước [width] x [height] điểm PDF, cắt gọn theo mép vùng.
  pw.Widget overlay(double width, double height) {
    final angle = _options.angleDeg * math.pi / 180;
    final centers = watermarkCenters(
      width: width,
      height: height,
      tileW: _w,
      tileH: _h,
      tiled: _options.tiled,
    );
    return pw.SizedBox(
      width: width,
      height: height,
      child: pw.ClipRect(
        child: pw.Stack(
          fit: pw.StackFit.expand,
          children: [
            for (final c in centers)
              pw.Positioned(
                left: c.x - _w / 2,
                top: c.y - _h / 2,
                child: pw.Transform.rotate(
                  angle: angle,
                  child: pw.Image(_image, width: _w, height: _h),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dấu chữ dạng bitmap để đóng thẳng lên ảnh (xuất JPG, hoặc PDF dựng từ ảnh
/// đã đóng dấu). Chỉ gồm kiểu cơ bản nên gửi sang isolate được.
class WatermarkRaster {
  const WatermarkRaster(this.png, this.angleDeg, this.tiled);

  /// Chữ đã vẽ trong suốt ở tỷ lệ chuẩn: trang rộng 595pt ↔ 2380px (4 px/pt).
  final Uint8List png;
  final double angleDeg;
  final bool tiled;

  static const double _pxPerPt = 4;
  static const double _refWidthPt = 595; // bề rộng trang A4

  /// `null` nếu chữ trống.
  static Future<WatermarkRaster?> create(WatermarkOptions options) async {
    if (options.isEmpty) return null;
    final color = Color(options.colorValue)
        .withValues(alpha: options.opacity.clamp(0.05, 1.0).toDouble());
    final png = await TextImage.renderPng(
      options.text.trim(),
      fontSize: options.fontSize * _pxPerPt,
      color: color,
    );
    return WatermarkRaster(png, options.angleDeg, options.tiled);
  }
}

/// Đóng dấu lên ảnh. Cỡ chữ tính theo cạnh ngắn của ảnh (≙ 595pt của trang
/// A4), nên cùng một cấu hình cho kết quả tương tự ở mọi độ phân giải.
img.Image stampWatermark(img.Image image, WatermarkRaster wm) {
  final stamp = img.decodePng(wm.png);
  if (stamp == null) return image;
  final out = image.convert(format: img.Format.uint8, numChannels: 3);
  final shorter = math.min(out.width, out.height);
  final scale =
      shorter / (WatermarkRaster._refWidthPt * WatermarkRaster._pxPerPt);
  final tile = img.copyResize(
    stamp,
    width: math.max(1, (stamp.width * scale).round()),
    interpolation: img.Interpolation.average,
  );
  final rotated = wm.angleDeg == 0
      ? tile
      : img.copyRotate(
          tile,
          angle: -wm.angleDeg,
          interpolation: img.Interpolation.linear,
        );
  final centers = watermarkCenters(
    width: out.width.toDouble(),
    height: out.height.toDouble(),
    tileW: tile.width.toDouble(),
    tileH: tile.height.toDouble(),
    tiled: wm.tiled,
  );
  for (final c in centers) {
    img.compositeImage(
      out,
      rotated,
      dstX: (c.x - rotated.width / 2).round(),
      dstY: (c.y - rotated.height / 2).round(),
    );
  }
  return out;
}
