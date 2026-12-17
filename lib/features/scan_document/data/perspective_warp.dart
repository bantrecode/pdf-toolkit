import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Tứ giác 4 góc theo thứ tự: trên-trái, trên-phải, dưới-phải, dưới-trái.
/// Toạ độ chuẩn hoá 0..1 theo ảnh (x/chiều rộng, y/chiều cao), phẳng 8 số.
typedef Quad = List<double>;

/// Khung mặc định: lùi vào 5% mỗi cạnh.
Quad defaultQuad() => const [0.05, 0.05, 0.95, 0.05, 0.95, 0.95, 0.05, 0.95];

/// Tứ giác lồi (không tự cắt) thì mới nắn phối cảnh được.
bool isConvexQuad(Quad q) {
  double? sign;
  for (var i = 0; i < 4; i++) {
    final ax = q[i * 2], ay = q[i * 2 + 1];
    final bx = q[((i + 1) % 4) * 2], by = q[((i + 1) % 4) * 2 + 1];
    final cx = q[((i + 2) % 4) * 2], cy = q[((i + 2) % 4) * 2 + 1];
    final cross = (bx - ax) * (cy - by) - (by - ay) * (cx - bx);
    if (cross.abs() < 1e-9) return false;
    sign ??= cross.sign;
    if (cross.sign != sign) return false;
  }
  return true;
}

/// Tham số nắn phối cảnh 1 file (gửi sang isolate nên chỉ gồm kiểu cơ bản).
class WarpRequest {
  const WarpRequest({
    required this.inputPath,
    required this.outputPath,
    required this.quad,
    this.quarterTurns = 0,
    this.maxSide = 4000,
    this.quality = 95,
  });

  final String inputPath;
  final String outputPath;
  final Quad quad;

  /// Xoay trước để toạ độ góc khớp ảnh người dùng đang thấy.
  final int quarterTurns;
  final int maxSide;
  final int quality;
}

/// Đọc ảnh, xoay, nắn 4 góc thành hình chữ nhật và ghi JPEG. Chạy trong isolate.
String warpFile(WarpRequest r) {
  final decoded = img.decodeImage(File(r.inputPath).readAsBytesSync());
  if (decoded == null) throw const FormatException('Không đọc được ảnh');
  var image = img.bakeOrientation(decoded);
  final turns = ((r.quarterTurns % 4) + 4) % 4;
  if (turns != 0) image = img.copyRotate(image, angle: turns * 90);
  final out = warpPerspective(image, r.quad, maxSide: r.maxSide);
  File(r.outputPath).writeAsBytesSync(img.encodeJpg(out, quality: r.quality));
  return r.outputPath;
}

/// Nắn tứ giác [quad] trong [source] thành ảnh chữ nhật (như CamScanner).
///
/// Kích thước đích lấy theo độ dài cạnh dài hơn của mỗi cặp cạnh đối. Mỗi
/// điểm đích (u, v) ∈ [0,1]² được ánh xạ ngược về ảnh gốc bằng phép biến đổi
/// phối cảnh (công thức Heckbert, hình vuông đơn vị → tứ giác) rồi nội suy
/// song tuyến tính.
img.Image warpPerspective(img.Image source, Quad quad, {int maxSide = 4000}) {
  final src = source.convert(format: img.Format.uint8, numChannels: 3);
  final sw = src.width;
  final sh = src.height;
  final x = [for (var i = 0; i < 4; i++) quad[i * 2] * sw];
  final y = [for (var i = 0; i < 4; i++) quad[i * 2 + 1] * sh];

  double dist(int a, int b) =>
      math.sqrt(math.pow(x[a] - x[b], 2) + math.pow(y[a] - y[b], 2));
  var ow = math.max(dist(0, 1), dist(3, 2)).round();
  var oh = math.max(dist(0, 3), dist(1, 2)).round();
  ow = math.max(ow, 1);
  oh = math.max(oh, 1);
  final longest = math.max(ow, oh);
  if (longest > maxSide) {
    final k = maxSide / longest;
    ow = math.max(1, (ow * k).round());
    oh = math.max(1, (oh * k).round());
  }

  // Hình vuông đơn vị -> tứ giác: x = (a u + b v + c) / (g u + h v + 1).
  final sx = x[0] - x[1] + x[2] - x[3];
  final sy = y[0] - y[1] + y[2] - y[3];
  double a, b, c, d, e, f, g, h;
  if (sx.abs() < 1e-9 && sy.abs() < 1e-9) {
    a = x[1] - x[0];
    b = x[2] - x[1];
    c = x[0];
    d = y[1] - y[0];
    e = y[2] - y[1];
    f = y[0];
    g = 0;
    h = 0;
  } else {
    final dx1 = x[1] - x[2], dx2 = x[3] - x[2];
    final dy1 = y[1] - y[2], dy2 = y[3] - y[2];
    final del = dx1 * dy2 - dx2 * dy1;
    g = (sx * dy2 - dx2 * sy) / del;
    h = (dx1 * sy - sx * dy1) / del;
    a = x[1] - x[0] + g * x[1];
    b = x[3] - x[0] + h * x[3];
    c = x[0];
    d = y[1] - y[0] + g * y[1];
    e = y[3] - y[0] + h * y[3];
    f = y[0];
  }

  final out = img.Image(width: ow, height: oh, numChannels: 3);
  final sp = src.toUint8List();
  final op = out.toUint8List();
  final maxX = sw - 1.0;
  final maxY = sh - 1.0;

  for (var j = 0; j < oh; j++) {
    final v = (j + 0.5) / oh;
    for (var i = 0; i < ow; i++) {
      final u = (i + 0.5) / ow;
      final w = g * u + h * v + 1;
      var px = (a * u + b * v + c) / w - 0.5;
      var py = (d * u + e * v + f) / w - 0.5;
      px = px < 0 ? 0 : (px > maxX ? maxX : px);
      py = py < 0 ? 0 : (py > maxY ? maxY : py);
      final x0 = px.floor();
      final y0 = py.floor();
      final x1 = math.min(x0 + 1, sw - 1);
      final y1 = math.min(y0 + 1, sh - 1);
      final fx = px - x0;
      final fy = py - y0;
      final i00 = (y0 * sw + x0) * 3;
      final i10 = (y0 * sw + x1) * 3;
      final i01 = (y1 * sw + x0) * 3;
      final i11 = (y1 * sw + x1) * 3;
      final o = (j * ow + i) * 3;
      for (var k = 0; k < 3; k++) {
        final top = sp[i00 + k] + (sp[i10 + k] - sp[i00 + k]) * fx;
        final bottom = sp[i01 + k] + (sp[i11 + k] - sp[i01 + k]) * fx;
        op[o + k] = (top + (bottom - top) * fy).round();
      }
    }
  }
  return out;
}
