import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Một điểm chạm (toạ độ logic) kèm thời điểm (ms) để suy ra tốc độ vuốt.
class InkPoint {
  const InkPoint(this.x, this.y, this.t);
  final double x;
  final double y;
  final int t;
}

/// Một nét vẽ liền (từ lúc đặt bút đến lúc nhấc bút).
class InkStroke {
  InkStroke({
    required this.colorValue,
    required this.baseWidth,
    List<InkPoint>? points,
  }) : points = points ?? [];

  final int colorValue;

  /// Độ dày nét chuẩn (px logic); độ dày thực tế dao động quanh giá trị này.
  final double baseWidth;
  final List<InkPoint> points;
}

/// Mẫu đã làm mượt: vị trí và độ dày tại mỗi điểm.
class InkSample {
  const InkSample(this.x, this.y, this.width);
  final double x;
  final double y;
  final double width;
}

/// Chuyển nét thô thành dãy mẫu mượt có nét thanh nét đậm.
///
/// Vuốt nhanh thì nét mảnh, vuốt chậm thì nét đậm (0.45x .. 1.5x [baseWidth]).
/// Độ dày được làm trơn bằng trung bình trượt và đường đi được làm mượt bằng
/// thuật toán Chaikin 1 vòng. Cả màn hình vẽ và bộ xuất PNG đều dùng hàm này
/// nên hình xuất ra giống hệt hình đang vẽ.
List<InkSample> inkSamples(InkStroke stroke) {
  final pts = stroke.points;
  if (pts.isEmpty) return const [];
  final base = stroke.baseWidth;
  if (pts.length == 1) {
    return [InkSample(pts[0].x, pts[0].y, base)];
  }

  // 1) Độ dày theo tốc độ (px / ms).
  final widths = List<double>.filled(pts.length, base);
  var smoothed = base;
  for (var i = 1; i < pts.length; i++) {
    final dt = math.max(1, pts[i].t - pts[i - 1].t);
    final dist = math.sqrt(
      math.pow(pts[i].x - pts[i - 1].x, 2) +
          math.pow(pts[i].y - pts[i - 1].y, 2),
    );
    final speed = dist / dt;
    final target = base * (1.5 - speed * 0.9).clamp(0.45, 1.5);
    smoothed = smoothed * 0.7 + target * 0.3;
    widths[i] = smoothed;
  }
  widths[0] = widths[1];

  // 2) Chaikin: mỗi đoạn thành 2 điểm ở 1/4 và 3/4.
  final out = <InkSample>[InkSample(pts.first.x, pts.first.y, widths.first)];
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    out.add(
      InkSample(
        a.x * 0.75 + b.x * 0.25,
        a.y * 0.75 + b.y * 0.25,
        widths[i] * 0.75 + widths[i + 1] * 0.25,
      ),
    );
    out.add(
      InkSample(
        a.x * 0.25 + b.x * 0.75,
        a.y * 0.25 + b.y * 0.75,
        widths[i] * 0.25 + widths[i + 1] * 0.75,
      ),
    );
  }
  out.add(InkSample(pts.last.x, pts.last.y, widths.last));
  return out;
}

/// Tham số xuất chữ ký (gửi sang isolate nên chỉ gồm kiểu cơ bản).
class InkRenderRequest {
  const InkRenderRequest({
    required this.strokes,
    required this.width,
    required this.height,
    this.scale = 2,
    this.padding = 6,
  });

  /// Mỗi nét: `[colorValue, baseWidth, x0, y0, t0, x1, y1, t1, ...]`.
  final List<List<double>> strokes;
  final int width;
  final int height;

  /// Hệ số phóng so với toạ độ logic để nét mịn hơn.
  final int scale;

  /// Viền giữ lại quanh chữ ký sau khi cắt (px ảnh).
  final int padding;

  static List<double> pack(InkStroke s) => [
    s.colorValue.toDouble(),
    s.baseWidth,
    for (final p in s.points) ...[p.x, p.y, p.t.toDouble()],
  ];

  static InkStroke unpack(List<double> raw) {
    final stroke = InkStroke(colorValue: raw[0].toInt(), baseWidth: raw[1]);
    for (var i = 2; i + 2 < raw.length; i += 3) {
      stroke.points.add(InkPoint(raw[i], raw[i + 1], raw[i + 2].toInt()));
    }
    return stroke;
  }
}

/// Vẽ các nét lên ảnh RGBA trong suốt, cắt sát viền, trả về PNG.
/// Trả về `null` nếu chưa vẽ gì. Chạy được trong isolate.
Uint8List? renderInkPng(InkRenderRequest r) {
  final canvas = img.Image(
    width: r.width * r.scale,
    height: r.height * r.scale,
    numChannels: 4,
  );
  var drew = false;
  for (final raw in r.strokes) {
    final stroke = InkRenderRequest.unpack(raw);
    final samples = inkSamples(stroke);
    if (samples.isEmpty) continue;
    final c = stroke.colorValue;
    final color = img.ColorRgba8(
      (c >> 16) & 0xFF,
      (c >> 8) & 0xFF,
      c & 0xFF,
      255,
    );
    for (var i = 0; i < samples.length; i++) {
      final a = samples[i];
      if (i == 0) {
        _dot(
          canvas,
          a.x * r.scale,
          a.y * r.scale,
          a.width * r.scale / 2,
          color,
        );
        drew = true;
        continue;
      }
      final prev = samples[i - 1];
      final dx = (a.x - prev.x) * r.scale;
      final dy = (a.y - prev.y) * r.scale;
      final len = math.sqrt(dx * dx + dy * dy);
      final steps = math.max(1, (len / 0.6).ceil());
      for (var s = 1; s <= steps; s++) {
        final f = s / steps;
        _dot(
          canvas,
          (prev.x + (a.x - prev.x) * f) * r.scale,
          (prev.y + (a.y - prev.y) * f) * r.scale,
          (prev.width + (a.width - prev.width) * f) * r.scale / 2,
          color,
        );
      }
    }
  }
  if (!drew) return null;
  final cropped = cropTransparent(canvas, padding: r.padding);
  if (cropped == null) return null;
  return Uint8List.fromList(img.encodePng(cropped));
}

void _dot(img.Image im, double x, double y, double radius, img.Color color) {
  img.fillCircle(
    im,
    x: x.round(),
    y: y.round(),
    radius: math.max(1, radius.round()),
    color: color,
    antialias: true,
  );
}

/// Cắt bỏ phần trong suốt quanh ảnh, chừa [padding] px. `null` nếu ảnh trống.
img.Image? cropTransparent(
  img.Image image, {
  int threshold = 8,
  int padding = 0,
}) {
  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.getPixel(x, y).a > threshold) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < 0) return null;
  final x0 = math.max(0, minX - padding);
  final y0 = math.max(0, minY - padding);
  final x1 = math.min(image.width - 1, maxX + padding);
  final y1 = math.min(image.height - 1, maxY + padding);
  return img.copyCrop(
    image,
    x: x0,
    y: y0,
    width: x1 - x0 + 1,
    height: y1 - y0 + 1,
  );
}
