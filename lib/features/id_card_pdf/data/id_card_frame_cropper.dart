import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Tỷ lệ thẻ chuẩn ISO/IEC 7810 ID-1 (thẻ ngân hàng, CCCD): 85.6 x 53.98 mm.
const double idCardAspect = 85.6 / 53.98;

/// Khung hướng dẫn (toạ độ màn hình) đặt giữa vùng xem trước, hơi lệch lên
/// để nút chụp không che. Dùng chung cho vẽ khung và cắt ảnh để hai nơi luôn khớp.
({double left, double top, double width, double height}) cardFrameRect(
  double viewW,
  double viewH,
) {
  var w = viewW * 0.88;
  var h = w / idCardAspect;
  final maxH = viewH * 0.6;
  if (h > maxH) {
    h = maxH;
    w = h * idCardAspect;
  }
  return (
    left: (viewW - w) / 2,
    top: (viewH - h) / 2 - viewH * 0.04,
    width: w,
    height: h,
  );
}

/// Đổi khung trên màn hình sang vùng cắt (pixel) trong ảnh chụp, giả định
/// bản xem trước hiển thị kiểu "cover" (phóng to phủ kín, cắt phần thừa).
({int x, int y, int w, int h}) frameToImageRect({
  required double viewW,
  required double viewH,
  required int imageW,
  required int imageH,
  required ({double left, double top, double width, double height}) frame,
}) {
  final scale = math.max(viewW / imageW, viewH / imageH);
  final offX = (viewW - imageW * scale) / 2;
  final offY = (viewH - imageH * scale) / 2;
  var x = ((frame.left - offX) / scale).round();
  var y = ((frame.top - offY) / scale).round();
  var w = (frame.width / scale).round();
  var h = (frame.height / scale).round();
  w = w.clamp(1, imageW);
  h = h.clamp(1, imageH);
  x = x.clamp(0, imageW - w);
  y = y.clamp(0, imageH - h);
  return (x: x, y: y, w: w, h: h);
}

/// Tham số cắt 1 ảnh chụp (gửi sang isolate nên chỉ gồm kiểu cơ bản).
class CardCropRequest {
  const CardCropRequest({
    required this.inputPath,
    required this.outputPath,
    required this.viewW,
    required this.viewH,
    this.maxWidth = 1600,
  });

  final String inputPath;
  final String outputPath;
  final double viewW;
  final double viewH;
  final int maxWidth;
}

/// Đọc ảnh chụp, xoay theo EXIF, cắt đúng phần nằm trong khung hướng dẫn,
/// ép đúng tỷ lệ thẻ và ghi JPEG. Chạy trong isolate.
String cropCardToFrame(CardCropRequest r) {
  final decoded = img.decodeImage(File(r.inputPath).readAsBytesSync());
  if (decoded == null) throw const FormatException('Ảnh không hợp lệ');
  var image = img.bakeOrientation(decoded);

  final rect = frameToImageRect(
    viewW: r.viewW,
    viewH: r.viewH,
    imageW: image.width,
    imageH: image.height,
    frame: cardFrameRect(r.viewW, r.viewH),
  );
  image = img.copyCrop(
    image,
    x: rect.x,
    y: rect.y,
    width: rect.w,
    height: rect.h,
  );

  if (image.width > r.maxWidth) {
    image = img.copyResize(
      image,
      width: r.maxWidth,
      height: (r.maxWidth / idCardAspect).round(),
      interpolation: img.Interpolation.average,
    );
  }
  File(r.outputPath).writeAsBytesSync(img.encodeJpg(image, quality: 92));
  return r.outputPath;
}
