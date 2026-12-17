import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/watermark.dart';
import '../../../core/utils/signature_placement.dart';
import 'ocr_service.dart';

/// Bộ lọc ảnh tài liệu (giống CamScanner).
enum ScanFilter {
  original('Gốc'),
  enhanced('Màu rõ nét'),
  magic('Màu sống động'),
  lighten('Làm sáng'),
  grayscale('Xám'),
  blackWhite('Đen trắng');

  const ScanFilter(this.label);
  final String label;
}

/// Tham số xử lý 1 trang (gửi sang isolate nên chỉ gồm kiểu cơ bản).
class ScanProcessRequest {
  const ScanProcessRequest({
    required this.inputPath,
    required this.outputPath,
    required this.filterIndex,
    required this.quarterTurns,
    required this.maxSide,
    required this.quality,
    this.brightness = 0,
    this.contrast = 1.0,
    this.watermark,
    this.signatures = const [],
  });

  final String inputPath;
  final String outputPath;
  final int filterIndex;
  final int quarterTurns;
  final int maxSide;
  final int quality;

  /// Độ sáng cộng thêm (-100..100) và hệ số tương phản (0.5..2.0).
  final int brightness;
  final double contrast;

  /// Dấu chữ đóng lên ảnh (chỉ khi xuất), `null` = không đóng dấu.
  final WatermarkRaster? watermark;

  /// Chữ ký gộp lên ảnh (toạ độ chuẩn hoá theo trang sau khi xoay).
  final List<SignatureRaster> signatures;
}

/// Đọc ảnh, xoay, thu nhỏ, áp bộ lọc và ghi JPEG. Chạy trong isolate.
String processScanImage(ScanProcessRequest r) {
  final bytes = File(r.inputPath).readAsBytesSync();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Không đọc được ảnh');

  var image = img.bakeOrientation(decoded);
  final turns = ((r.quarterTurns % 4) + 4) % 4;
  if (turns != 0) image = img.copyRotate(image, angle: turns * 90);

  final longest = image.width > image.height ? image.width : image.height;
  if (longest > r.maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: r.maxSide)
        : img.copyResize(image, height: r.maxSide);
  }

  image = applyScanFilter(image, ScanFilter.values[r.filterIndex]);
  image = applyAdjustment(
    image,
    brightness: r.brightness,
    contrast: r.contrast,
  );
  final wm = r.watermark;
  if (wm != null) image = stampWatermark(image, wm);
  if (r.signatures.isNotEmpty) image = stampSignatures(image, r.signatures);

  File(r.outputPath).writeAsBytesSync(img.encodeJpg(image, quality: r.quality));
  return r.outputPath;
}

/// Áp bộ lọc lên ảnh (trả về ảnh RGB 8-bit).
img.Image applyScanFilter(img.Image source, ScanFilter filter) {
  final image = source.convert(format: img.Format.uint8, numChannels: 3);
  if (filter == ScanFilter.original) return image;

  final w = image.width;
  final h = image.height;
  final pixels = image.toUint8List();
  final illum = _illuminationMap(image);

  for (var i = 0; i < w * h; i++) {
    final o = i * 3;
    final r = pixels[o];
    final g = pixels[o + 1];
    final b = pixels[o + 2];
    // Độ sáng nền giấy tại điểm này (đã làm mờ) để loại bóng đổ/ánh sáng lệch.
    final bg = illum[i] < 1 ? 1 : illum[i];
    final scale = 255 / bg;

    switch (filter) {
      case ScanFilter.enhanced:
        pixels[o] = _contrast((r * scale).round());
        pixels[o + 1] = _contrast((g * scale).round());
        pixels[o + 2] = _contrast((b * scale).round());
      case ScanFilter.magic:
        final nr = r * scale;
        final ng = g * scale;
        final nb = b * scale;
        final gray = 0.299 * nr + 0.587 * ng + 0.114 * nb;
        pixels[o] = _contrast((gray + (nr - gray) * 1.35).round());
        pixels[o + 1] = _contrast((gray + (ng - gray) * 1.35).round());
        pixels[o + 2] = _contrast((gray + (nb - gray) * 1.35).round());
      case ScanFilter.lighten:
        pixels[o] = _gamma(_contrast((r * scale).round()));
        pixels[o + 1] = _gamma(_contrast((g * scale).round()));
        pixels[o + 2] = _gamma(_contrast((b * scale).round()));
      case ScanFilter.grayscale:
        final y = _contrast(
          ((0.299 * r + 0.587 * g + 0.114 * b) * scale).round(),
        );
        pixels[o] = y;
        pixels[o + 1] = y;
        pixels[o + 2] = y;
      case ScanFilter.blackWhite:
        final lum = (0.299 * r + 0.587 * g + 0.114 * b) * scale;
        final v = lum < 185 ? 0 : 255;
        pixels[o] = v;
        pixels[o + 1] = v;
        pixels[o + 2] = v;
      case ScanFilter.original:
        break;
    }
  }
  return image;
}

/// Tăng tương phản nhẹ: kéo giãn quanh mức 128 và làm trắng giấy.
int _contrast(int v) {
  final c = ((v - 128) * 1.12 + 128 + 6).round();
  return c < 0 ? 0 : (c > 255 ? 255 : c);
}

/// Làm sáng vùng tối/trung tính (gamma 0.75) nhưng giữ nguyên trắng/đen tuyệt đối.
int _gamma(int v) {
  final c = (255 * math.pow(v / 255, 0.75)).round();
  return c < 0 ? 0 : (c > 255 ? 255 : c);
}

/// Chỉnh độ sáng (cộng) và tương phản (nhân quanh mức 128) bằng bảng tra.
/// Không đổi gì nếu giá trị mặc định (0 / 1.0).
img.Image applyAdjustment(
  img.Image source, {
  int brightness = 0,
  double contrast = 1.0,
}) {
  if (brightness == 0 && contrast == 1.0) return source;
  final lut = List<int>.generate(256, (v) {
    final c = ((v - 128) * contrast + 128 + brightness).round();
    return c < 0 ? 0 : (c > 255 ? 255 : c);
  });
  final image = source.convert(format: img.Format.uint8, numChannels: 3);
  final pixels = image.toUint8List();
  for (var i = 0; i < pixels.length; i++) {
    pixels[i] = lut[pixels[i]];
  }
  return image;
}

/// Bản đồ độ sáng nền (mỗi điểm 1 byte) lấy từ ảnh thu nhỏ rồi làm mờ.
Uint8List _illuminationMap(img.Image image) {
  final w = image.width;
  final h = image.height;
  final smallW = (w / 16).round().clamp(8, w);
  var small = img.copyResize(
    image,
    width: smallW,
    interpolation: img.Interpolation.average,
  );
  small = img.gaussianBlur(small, radius: 2);
  final big = img.copyResize(
    small,
    width: w,
    height: h,
    interpolation: img.Interpolation.linear,
  );
  final p = big.convert(format: img.Format.uint8, numChannels: 3).toUint8List();
  final out = Uint8List(w * h);
  for (var i = 0; i < out.length; i++) {
    final o = i * 3;
    out[i] = (0.299 * p[o] + 0.587 * p[o + 1] + 0.114 * p[o + 2]).round();
  }
  return out;
}

/// Khổ giấy khi xuất PDF.
enum ScanPaper {
  a4('A4'),
  fitImage('Theo ảnh');

  const ScanPaper(this.label);
  final String label;
}

/// Tham số tạo PDF từ các ảnh trang đã xử lý.
class ScanPdfRequest {
  const ScanPdfRequest({
    required this.imagePaths,
    required this.outputPath,
    this.paper = ScanPaper.a4,
    this.textLayers,
    this.fontBytes,
  });
  final List<String> imagePaths;
  final ScanPaper paper;

  /// Lớp chữ OCR vô hình cho từng trang (cùng thứ tự [imagePaths]); `null` =
  /// PDF chỉ có ảnh. Cần [fontBytes] (font Unicode có tiếng Việt).
  final List<List<OcrLine>>? textLayers;
  final Uint8List? fontBytes;
  final String outputPath;
}

/// A4: mỗi ảnh vừa khít 1 trang A4 (dọc/ngang theo ảnh).
/// Theo ảnh: trang có đúng tỷ lệ ảnh, không viền trắng.
Future<String> buildScanPdf(ScanPdfRequest r) async {
  final doc = pw.Document();
  final fontBytes = r.fontBytes;
  final layers = r.textLayers;
  final font = (fontBytes != null && layers != null)
      ? pw.Font.ttf(ByteData.sublistView(fontBytes))
      : null;
  for (var index = 0; index < r.imagePaths.length; index++) {
    final bytes = File(r.imagePaths[index]).readAsBytesSync();
    final image = pw.MemoryImage(bytes);
    final iw = (image.width ?? 1).toDouble();
    final ih = (image.height ?? 1).toDouble();
    final PdfPageFormat format;
    if (r.paper == ScanPaper.fitImage) {
      // Quy đổi pixel sang điểm PDF ở 150 DPI (72 / 150).
      const k = 72 / 150;
      format = PdfPageFormat(iw * k, ih * k);
    } else {
      format = iw > ih ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    }

    // Vùng ảnh thực sự hiển thị trên trang (A4 thì ảnh nằm giữa, vừa khít).
    final fit = r.paper == ScanPaper.fitImage;
    final scale = math.min(format.width / iw, format.height / ih);
    final dw = fit ? format.width : iw * scale;
    final dh = fit ? format.height : ih * scale;
    final ox = (format.width - dw) / 2;
    final oy = (format.height - dh) / 2;
    final lines = (font != null && index < layers!.length)
        ? layers[index]
        : const <OcrLine>[];

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          fit: pw.StackFit.expand,
          children: [
            pw.Positioned(
              left: ox,
              top: oy,
              child: pw.SizedBox(
                width: dw,
                height: dh,
                child: pw.Image(image, fit: pw.BoxFit.fill),
              ),
            ),
            // Chữ vô hình (chế độ hiển thị 3 Tr) đặt đúng vị trí dòng chữ trong
            // ảnh: nhìn thấy ảnh, nhưng bôi đen/tìm kiếm/sao chép được chữ.
            for (final line in lines)
              pw.Positioned(
                left: ox + line.left * dw,
                top: oy + line.top * dh,
                child: pw.SizedBox(
                  width: math.max(1, line.width * dw),
                  height: math.max(1, line.height * dh),
                  child: pw.FittedBox(
                    fit: pw.BoxFit.fill,
                    child: pw.Text(
                      line.text,
                      softWrap: false,
                      style: pw.TextStyle(
                        font: font,
                        fontSize: 20,
                        renderingMode: PdfTextRenderingMode.invisible,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
  File(r.outputPath).writeAsBytesSync(await doc.save());
  return r.outputPath;
}
