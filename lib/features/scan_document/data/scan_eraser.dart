import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Một nét bút xoá. Toạ độ chuẩn hoá theo ảnh (x/chiều rộng, y/chiều cao) và
/// bán kính tính theo tỷ lệ chiều rộng ảnh, nên dùng được cho bản xem trước
/// lẫn ảnh gốc độ phân giải cao.
class EraseStroke {
  const EraseStroke(this.points, this.radius);

  /// Dạng phẳng: x0, y0, x1, y1, ...
  final List<double> points;

  /// Bán kính nét bút = [radius] * chiều rộng ảnh.
  final double radius;
}

/// Tham số xoá trên 1 file ảnh (gửi sang isolate nên chỉ gồm kiểu cơ bản).
class EraseRequest {
  const EraseRequest({
    required this.inputPath,
    required this.outputPath,
    required this.strokes,
    this.quarterTurns = 0,
    this.maxSide = 0,
    this.quality = 95,
  });

  final String inputPath;
  final String outputPath;
  final List<EraseStroke> strokes;

  /// Xoay trước khi xoá để toạ độ nét bút khớp với ảnh người dùng đang thấy.
  final int quarterTurns;

  /// 0 = giữ nguyên kích thước.
  final int maxSide;
  final int quality;
}

/// Đọc ảnh, xoay, (thu nhỏ), xoá các nét và ghi JPEG. Chạy trong isolate.
String eraseFile(EraseRequest r) {
  final decoded = img.decodeImage(File(r.inputPath).readAsBytesSync());
  if (decoded == null) throw const FormatException('Không đọc được ảnh');
  var image = img.bakeOrientation(decoded);
  final turns = ((r.quarterTurns % 4) + 4) % 4;
  if (turns != 0) image = img.copyRotate(image, angle: turns * 90);
  if (r.maxSide > 0) {
    final longest = math.max(image.width, image.height);
    if (longest > r.maxSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: r.maxSide)
          : img.copyResize(image, height: r.maxSide);
    }
  }
  image = eraseStrokes(image, r.strokes);
  File(r.outputPath).writeAsBytesSync(img.encodeJpg(image, quality: r.quality));
  return r.outputPath;
}

const int _tile = 128;
const int _ringMask = 1; // viền mờ quanh nét (pha trộn một nửa)
const int _coreMask = 2; // lõi nét (thay hoàn toàn)

/// Xoá các nét bằng cách lấp màu nền giấy xung quanh (không dùng AI).
///
/// Giải thuật:
/// 1. Vẽ nét thành mặt nạ: lõi (bán kính + 1px, che cả quầng nét mực) và một
///    viền mờ 3px bên ngoài để hoà màu, không để lại mép cứng.
/// 2. Chia vùng cần xoá thành ô 128x128. Mỗi ô lấy một vùng làm việc rộng hơn
///    ô một khoảng R (~2 lần bán kính bút) để có đủ giấy xung quanh.
/// 3. Ước lượng độ sáng giấy trong vùng: phân vị 80% của độ sáng các điểm nằm
///    ngoài mặt nạ. Chỉ điểm sáng ≥ (độ sáng giấy - 25) mới được coi là *giấy*,
///    nên mực/chữ in nằm cạnh vết xoá không làm bẩn màu lấp.
/// 4. Dựng ảnh tích phân (tổng điểm giấy và tổng R,G,B của chúng). Màu lấp cho
///    mỗi điểm bị che = trung bình điểm giấy trong khung R quanh nó, tính O(1)
///    nên nhanh, và tự theo ánh sáng/bóng đổ cục bộ của trang.
/// 5. Thiếu giấy quanh điểm đó (vết quá lớn) thì mở rộng ra cả vùng làm việc.
///    Điểm bị che không dùng làm nguồn nên kết quả không phụ thuộc thứ tự ô.
img.Image eraseStrokes(img.Image source, List<EraseStroke> strokes) {
  final image = source.convert(format: img.Format.uint8, numChannels: 3);
  if (strokes.isEmpty) return image;
  final w = image.width;
  final h = image.height;
  final px = image.toUint8List();

  final mask = Uint8List(w * h);
  final tw = (w + _tile - 1) ~/ _tile;
  final th = (h + _tile - 1) ~/ _tile;
  final dirty = Uint8List(tw * th);

  var maxRadius = 0.0;
  for (final s in strokes) {
    maxRadius = math.max(maxRadius, s.radius * w);
  }
  for (final (extra, value) in const [(4.0, _ringMask), (1.0, _coreMask)]) {
    for (final s in strokes) {
      _paintStroke(mask, dirty, w, h, tw, s, s.radius * w + extra, value);
    }
  }

  final reach = (maxRadius * 2).round().clamp(24, 200);
  for (var ty = 0; ty < th; ty++) {
    for (var tx = 0; tx < tw; tx++) {
      if (dirty[ty * tw + tx] == 0) continue;
      _fillTile(px, mask, w, h, tx * _tile, ty * _tile, reach);
    }
  }
  return image;
}

/// Vẽ nét (chuỗi hình viên nang) lên mặt nạ; chỉ nâng giá trị, không hạ.
void _paintStroke(
  Uint8List mask,
  Uint8List dirty,
  int w,
  int h,
  int tw,
  EraseStroke s,
  double radius,
  int value,
) {
  final p = s.points;
  if (p.length < 2) return;
  final count = p.length ~/ 2;
  final segments = count == 1 ? 1 : count - 1;
  final r2 = radius * radius;
  for (var i = 0; i < segments; i++) {
    final ax = p[i * 2] * w;
    final ay = p[i * 2 + 1] * h;
    final j = count == 1 ? i : i + 1;
    final bx = p[j * 2] * w;
    final by = p[j * 2 + 1] * h;
    final x0 = (math.min(ax, bx) - radius).floor().clamp(0, w - 1);
    final x1 = (math.max(ax, bx) + radius).ceil().clamp(0, w - 1);
    final y0 = (math.min(ay, by) - radius).floor().clamp(0, h - 1);
    final y1 = (math.max(ay, by) + radius).ceil().clamp(0, h - 1);
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        var t = len2 == 0 ? 0.0 : ((x - ax) * dx + (y - ay) * dy) / len2;
        t = t < 0 ? 0 : (t > 1 ? 1 : t);
        final ex = x - (ax + dx * t);
        final ey = y - (ay + dy * t);
        if (ex * ex + ey * ey <= r2) {
          final idx = y * w + x;
          if (mask[idx] < value) mask[idx] = value;
          dirty[(y ~/ _tile) * tw + (x ~/ _tile)] = 1;
        }
      }
    }
  }
}

void _fillTile(
  Uint8List px,
  Uint8List mask,
  int w,
  int h,
  int x0,
  int y0,
  int reach,
) {
  final x1 = math.min(w, x0 + _tile);
  final y1 = math.min(h, y0 + _tile);
  final rx0 = math.max(0, x0 - reach);
  final ry0 = math.max(0, y0 - reach);
  final rx1 = math.min(w, x1 + reach);
  final ry1 = math.min(h, y1 + reach);
  final rw = rx1 - rx0;
  final rh = ry1 - ry0;

  int gray(int i) =>
      (px[i * 3] * 77 + px[i * 3 + 1] * 150 + px[i * 3 + 2] * 29) >> 8;

  // Độ sáng giấy trong vùng làm việc (phân vị 80% của điểm ngoài mặt nạ).
  final hist = List<int>.filled(256, 0);
  var total = 0;
  for (var y = ry0; y < ry1; y++) {
    for (var x = rx0; x < rx1; x++) {
      final i = y * w + x;
      if (mask[i] == 0) {
        hist[gray(i)]++;
        total++;
      }
    }
  }
  if (total == 0) return;
  var acc = 0;
  var paper = 255;
  for (var g = 0; g < 256; g++) {
    acc += hist[g];
    if (acc >= total * 0.8) {
      paper = g;
      break;
    }
  }
  final threshold = math.max(0, paper - 25);

  // Ảnh tích phân của điểm giấy: số điểm, tổng R, G, B.
  final iw = rw + 1;
  final size = iw * (rh + 1);
  final cnt = Int32List(size);
  final sr = Int32List(size);
  final sg = Int32List(size);
  final sb = Int32List(size);
  for (var y = 0; y < rh; y++) {
    var rc = 0, rr = 0, rg = 0, rb = 0;
    for (var x = 0; x < rw; x++) {
      final i = (ry0 + y) * w + (rx0 + x);
      if (mask[i] == 0 && gray(i) >= threshold) {
        rc++;
        rr += px[i * 3];
        rg += px[i * 3 + 1];
        rb += px[i * 3 + 2];
      }
      final k = (y + 1) * iw + x + 1;
      final up = y * iw + x + 1;
      cnt[k] = cnt[up] + rc;
      sr[k] = sr[up] + rr;
      sg[k] = sg[up] + rg;
      sb[k] = sb[up] + rb;
    }
  }

  int box(Int32List a, int l, int t, int r, int b) =>
      a[b * iw + r] - a[t * iw + r] - a[b * iw + l] + a[t * iw + l];

  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = y * w + x;
      final m = mask[i];
      if (m == 0) continue;
      var l = math.max(0, x - rx0 - reach);
      var t = math.max(0, y - ry0 - reach);
      var r = math.min(rw, x - rx0 + reach + 1);
      var b = math.min(rh, y - ry0 + reach + 1);
      var n = box(cnt, l, t, r, b);
      if (n < 16) {
        l = 0;
        t = 0;
        r = rw;
        b = rh;
        n = box(cnt, l, t, r, b);
        if (n == 0) continue;
      }
      final alpha = m == _coreMask ? 1.0 : 0.6;
      final o = i * 3;
      px[o] = _mix(px[o], box(sr, l, t, r, b) / n, alpha);
      px[o + 1] = _mix(px[o + 1], box(sg, l, t, r, b) / n, alpha);
      px[o + 2] = _mix(px[o + 2], box(sb, l, t, r, b) / n, alpha);
    }
  }
}

int _mix(int orig, double bg, double alpha) =>
    (orig * (1 - alpha) + bg * alpha).round().clamp(0, 255);
