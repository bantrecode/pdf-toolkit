import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import 'package:image/image.dart' as img;

/// Vị trí chữ ký trên 1 trang, theo toạ độ chuẩn hoá (0..1) nên không phụ
/// thuộc kích thước hiển thị hay độ phân giải ảnh.
class SignaturePlacement {
  const SignaturePlacement({
    required this.path,
    required this.aspect,
    this.cx = 0.5,
    this.cy = 0.5,
    this.width = 0.3,
    this.rotation = 0,
  });

  /// File PNG chữ ký.
  final String path;

  /// Tỉ lệ cao / rộng của ảnh chữ ký (giữ nguyên khi phóng).
  final double aspect;

  /// Tâm chữ ký / kích thước trang (0..1).
  final double cx;
  final double cy;

  /// Bề rộng chữ ký / bề rộng trang (0..1).
  final double width;

  /// Góc xoay (radian), dương = theo chiều kim đồng hồ (như màn hình).
  final double rotation;

  SignaturePlacement copyWith({
    double? cx,
    double? cy,
    double? width,
    double? rotation,
  }) => SignaturePlacement(
    path: path,
    aspect: aspect,
    cx: (cx ?? this.cx).clamp(0.0, 1.0),
    cy: (cy ?? this.cy).clamp(0.0, 1.0),
    width: (width ?? this.width).clamp(0.04, 1.0),
    rotation: rotation ?? this.rotation,
  );
}

/// Toạ độ pixel của chữ ký trên ảnh/trang kích thước [imageSize].
class SignaturePixels {
  const SignaturePixels({
    required this.center,
    required this.width,
    required this.height,
    required this.rotation,
  });
  final Offset center;
  final double width;
  final double height;
  final double rotation;
}

/// Đổi vị trí đo trên màn hình (khung hiển thị [box]) sang toạ độ chuẩn hoá.
SignaturePlacement placementFromScreen({
  required String path,
  required double aspect,
  required Offset center,
  required double screenWidth,
  required Size box,
  double rotation = 0,
}) => SignaturePlacement(
  path: path,
  aspect: aspect,
  cx: (center.dx / box.width).clamp(0.0, 1.0),
  cy: (center.dy / box.height).clamp(0.0, 1.0),
  width: (screenWidth / box.width).clamp(0.04, 1.0),
  rotation: rotation,
);

/// Đổi toạ độ chuẩn hoá sang pixel của ảnh/trang kích thước [size].
SignaturePixels placementToPixels(SignaturePlacement p, Size size) {
  final w = p.width * size.width;
  return SignaturePixels(
    center: Offset(p.cx * size.width, p.cy * size.height),
    width: w,
    height: w * p.aspect,
    rotation: p.rotation,
  );
}

/// Chữ ký đã nạp PNG, gửi sang isolate để đóng lên ảnh.
class SignatureRaster {
  const SignatureRaster(this.png, this.placement);
  final Uint8List png;
  final SignaturePlacement placement;

  static Future<SignatureRaster> load(SignaturePlacement p) async =>
      SignatureRaster(await File(p.path).readAsBytes(), p);
}

/// Tỉ lệ cao/rộng của PNG chữ ký.
double signatureAspect(Uint8List png) {
  final d = img.decodePng(png);
  if (d == null || d.width == 0) return 0.4;
  return d.height / d.width;
}

/// Gộp (flatten) các chữ ký lên pixel của [image]. Chữ ký có nền trong suốt
/// nên chỉ phần nét mực được đóng lên.
img.Image stampSignatures(img.Image image, List<SignatureRaster> signatures) {
  if (signatures.isEmpty) return image;
  final out = image.convert(format: img.Format.uint8, numChannels: 3);
  final size = Size(out.width.toDouble(), out.height.toDouble());
  for (final s in signatures) {
    final src = img.decodePng(s.png);
    if (src == null) continue;
    final px = placementToPixels(s.placement, size);
    final w = math.max(1, px.width.round());
    final h = math.max(1, px.height.round());
    var stamp = img.copyResize(
      src,
      width: w,
      height: h,
      interpolation: img.Interpolation.average,
    );
    if (px.rotation != 0) {
      stamp = img.copyRotate(
        stamp,
        angle: px.rotation * 180 / math.pi,
        interpolation: img.Interpolation.linear,
      );
    }
    img.compositeImage(
      out,
      stamp,
      dstX: (px.center.dx - stamp.width / 2).round(),
      dstY: (px.center.dy - stamp.height / 2).round(),
    );
  }
  return out;
}
