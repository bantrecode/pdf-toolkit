import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as rx;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/pdf_page_assembler.dart';
import '../../../core/utils/pdf_raster.dart';
import '../../../core/utils/signature_placement.dart';

/// 1 trang trong màn hình sắp xếp: trang gốc [source] (từ 0) và số lần xoay 90°.
class PageEdit {
  const PageEdit(this.source, [this.quarterTurns = 0]);
  final int source;
  final int quarterTurns;

  PageEdit rotated() => PageEdit(source, (quarterTurns + 1) % 4);
}

/// Các thao tác PDF nâng cao. Mọi file ra nằm trong thư mục riêng của app.
class PdfToolsService {
  PdfToolsService({Future<String> Function()? outputDir})
    : _outputDir = outputDir ?? _defaultOutputDir;

  final Future<String> Function() _outputDir;

  static Future<String> _defaultOutputDir() async =>
      (await FileUtils.outputDirectory()).path;

  /// Sắp xếp lại / xoay / xoá trang. Giữ nguyên chữ và vector (không render lại).
  Future<String> organize(String inputPath, List<PageEdit> edits) async {
    if (edits.isEmpty) throw const PdfProcessException('Không còn trang nào');
    final source = await PdfPageAssembler.open(inputPath, 0);
    try {
      final count = source.pages.length;
      if (edits.any((e) => e.source < 0 || e.source >= count)) {
        throw const PdfProcessException('Số trang không hợp lệ');
      }
      final out = p.join(
        await _outputDir(),
        FileUtils.timestampedName('Organized_${_base(inputPath)}'),
      );
      await PdfPageAssembler.write(out, [
        for (final e in edits) _rotate(source.pages[e.source], e.quarterTurns),
      ]);
      return out;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không sắp xếp được file PDF');
    } finally {
      await source.dispose();
    }
  }

  static rx.PdfPage _rotate(rx.PdfPage page, int turns) {
    var result = page;
    for (var i = 0; i < turns % 4; i++) {
      result = result.rotatedCW90();
    }
    return result;
  }

  /// Lưu mọi trang thành ảnh JPG (~150 dpi) trong 1 thư mục con. Trả về danh sách file.
  Future<List<String>> toImages(
    String inputPath, {
    void Function(int done, int total)? onProgress,
  }) async {
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      final stamp = FileUtils.timestampedName('Images_${_base(inputPath)}')
          .replaceAll('.pdf', '');
      final dir = Directory(p.join(await _outputDir(), stamp));
      await dir.create(recursive: true);
      final files = <String>[];
      final total = doc.pages.length;
      for (var i = 0; i < total; i++) {
        final jpg = await PdfRaster.renderJpeg(
          doc.pages[i],
          scale: 150 / 72,
          quality: 90,
        );
        final f = File(p.join(dir.path, 'trang_${i + 1}.jpg'));
        await f.writeAsBytes(jpg, flush: true);
        files.add(f.path);
        onProgress?.call(i + 1, total);
      }
      return files;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không chuyển được PDF sang ảnh');
    } finally {
      await doc.dispose();
    }
  }

  /// Lấy chữ có sẵn trong PDF (PDF chụp/quét thành ảnh sẽ không có chữ).
  Future<String> extractText(String inputPath) async {
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      final buf = StringBuffer();
      for (var i = 0; i < doc.pages.length; i++) {
        final text = (await doc.pages[i].loadText())?.fullText.trim() ?? '';
        if (text.isEmpty) continue;
        if (buf.isNotEmpty) buf.write('\n\n');
        buf.write('--- Trang ${i + 1} ---\n$text');
      }
      return buf.toString();
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không đọc được chữ trong PDF');
    } finally {
      await doc.dispose();
    }
  }

  /// Chèn watermark (ảnh PNG trong suốt) và/hoặc số trang.
  /// Đánh đổi: trang được render thành ảnh nên mất chữ chọn được.
  Future<String> stamp(
    String inputPath, {
    Uint8List? watermarkPng,
    bool pageNumbers = false,
    void Function(int done, int total)? onProgress,
  }) async {
    if (watermarkPng == null && !pageNumbers) {
      throw const PdfProcessException('Chưa chọn watermark hay số trang');
    }
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      final total = doc.pages.length;
      final out = pw.Document(compress: true);
      final wm = watermarkPng == null ? null : pw.MemoryImage(watermarkPng);
      for (var i = 0; i < total; i++) {
        final page = doc.pages[i];
        final bg = pw.MemoryImage(
          await PdfRaster.renderJpeg(page, scale: 2.0, quality: 85),
        );
        final w = page.width;
        final h = page.height;
        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(w, h),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Stack(
              children: [
                pw.Positioned(
                  left: 0,
                  top: 0,
                  child: pw.Image(bg, width: w, height: h, fit: pw.BoxFit.fill),
                ),
                if (wm != null)
                  pw.Positioned(
                    left: 0,
                    top: 0,
                    child: pw.SizedBox(
                      width: w,
                      height: h,
                      child: pw.Center(
                        child: pw.Transform.rotate(
                          angle: math.pi / 6,
                          child: pw.Image(wm, width: w * 0.7),
                        ),
                      ),
                    ),
                  ),
                if (pageNumbers)
                  pw.Positioned(
                    left: 0,
                    bottom: 14,
                    child: pw.SizedBox(
                      width: w,
                      child: pw.Center(
                        child: pw.Text(
                          '${i + 1} / $total',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        onProgress?.call(i + 1, total);
      }
      final path = p.join(
        await _outputDir(),
        FileUtils.timestampedName('Stamped_${_base(inputPath)}'),
      );
      await File(path).writeAsBytes(await out.save(), flush: true);
      return path;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không chèn được watermark / số trang');
    } finally {
      await doc.dispose();
    }
  }

  /// Số trang của PDF.
  Future<int> pageCount(String inputPath) async {
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      return doc.pages.length;
    } finally {
      await doc.dispose();
    }
  }

  /// Render 1 trang (từ 0) thành JPG tạm để người dùng đặt chữ ký lên.
  Future<String> renderPage(String inputPath, int index) async {
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      if (index < 0 || index >= doc.pages.length) {
        throw const PdfProcessException('Số trang không hợp lệ');
      }
      final jpg = await PdfRaster.renderJpeg(
        doc.pages[index],
        scale: 1.5,
        quality: 85,
      );
      final dir = await Directory.systemTemp.createTemp('sign_page_');
      final f = File(p.join(dir.path, 'page_${index + 1}.jpg'));
      await f.writeAsBytes(jpg, flush: true);
      return f.path;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không mở được trang để ký');
    } finally {
      await doc.dispose();
    }
  }

  /// Chèn chữ ký lên các trang ([byPage]: số trang từ 0 -> danh sách vị trí
  /// chuẩn hoá). Đánh đổi: các trang được render lại thành ảnh nên mất chữ
  /// chọn được (giống chèn watermark).
  Future<String> sign(
    String inputPath,
    Map<int, List<SignaturePlacement>> byPage, {
    void Function(int done, int total)? onProgress,
  }) async {
    final signed = {
      for (final e in byPage.entries)
        if (e.value.isNotEmpty) e.key: e.value,
    };
    if (signed.isEmpty) {
      throw const PdfProcessException('Chưa đặt chữ ký nào');
    }
    final doc = await PdfPageAssembler.open(inputPath, 0);
    try {
      final total = doc.pages.length;
      final out = pw.Document(compress: true);
      for (var i = 0; i < total; i++) {
        final page = doc.pages[i];
        final w = page.width;
        final h = page.height;
        final bg = pw.MemoryImage(
          await PdfRaster.renderJpeg(page, scale: 2.0, quality: 88),
        );
        final marks = <pw.Widget>[];
        for (final sp in signed[i] ?? const <SignaturePlacement>[]) {
          final px = placementToPixels(sp, Size(w, h));
          final image = pw.MemoryImage(await File(sp.path).readAsBytes());
          marks.add(
            pw.Positioned(
              left: px.center.dx - px.width / 2,
              top: px.center.dy - px.height / 2,
              child: pw.SizedBox(
                width: px.width,
                height: px.height,
                // Màn hình xoay theo chiều kim đồng hồ, PDF theo ngược chiều.
                child: pw.Transform.rotate(
                  angle: -px.rotation,
                  child: pw.Image(image, fit: pw.BoxFit.fill),
                ),
              ),
            ),
          );
        }
        out.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(w, h),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Stack(
              children: [
                pw.Positioned(
                  left: 0,
                  top: 0,
                  child: pw.Image(bg, width: w, height: h, fit: pw.BoxFit.fill),
                ),
                ...marks,
              ],
            ),
          ),
        );
        onProgress?.call(i + 1, total);
      }
      final path = p.join(
        await _outputDir(),
        FileUtils.timestampedName('Signed_${_base(inputPath)}'),
      );
      await File(path).writeAsBytes(await out.save(), flush: true);
      return path;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PdfProcessException('Không chèn được chữ ký');
    } finally {
      await doc.dispose();
    }
  }

  static String _base(String path) => p.basenameWithoutExtension(path);
}
