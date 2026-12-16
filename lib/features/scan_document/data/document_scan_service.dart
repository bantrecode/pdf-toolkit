import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/platform_support.dart';
import 'scan_image_processor.dart';

/// Quét/nhập ảnh tài liệu, xử lý bộ lọc và xuất PDF.
/// - Di động: máy quét có tự nhận diện cạnh giấy (ML Kit / VisionKit).
/// - Desktop: chọn file ảnh từ máy (không có camera quét).
class DocumentScanService {
  DocumentScanService({this.workDir, this.outputDir});

  final Directory? workDir;
  final Directory? outputDir;
  int _counter = 0;

  static const previewMaxSide = 1200;
  static const exportMaxSide = 2200;

  Future<Directory> _work() async {
    final custom = workDir;
    if (custom != null) {
      await custom.create(recursive: true);
      return custom;
    }
    final tmp = await getTemporaryDirectory();
    final dir = Directory(p.join(tmp.path, 'scan_work'));
    await dir.create(recursive: true);
    return dir;
  }

  String _uniqueName(String ext) =>
      '${DateTime.now().microsecondsSinceEpoch}_${_counter++}$ext';

  /// Mở máy quét (camera, có nút nhập từ thư viện). Trả về danh sách ảnh đã cắt.
  Future<List<String>> scanWithCamera({int maxPages = 50}) async {
    if (!PlatformSupport.supportsCameraAndCrop) return pickImages();
    try {
      final result = await CunningDocumentScanner.scanDocuments(
        noOfPages: maxPages,
        scannerSource: ScannerSource.cameraAndGallery,
      );
      if (result == null) return const [];
      return await _copyToWork(result.images);
    } on CunningDocumentScannerException catch (e) {
      if (e.code == 'permission_denied') {
        throw const AppException(
            'Chưa có quyền dùng camera. Hãy cấp quyền trong Cài đặt.');
      }
      throw const AppException('Không mở được máy quét tài liệu');
    }
  }

  /// Chọn nhiều ảnh từ máy (dùng trên desktop hoặc khi nhập ảnh có sẵn).
  Future<List<String>> pickImages() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'bmp'],
    );
    final work = await _work();
    final out = <String>[];
    for (final f in picked) {
      final ext = p.extension(f.name).isEmpty ? '.jpg' : p.extension(f.name);
      final dest = p.join(work.path, _uniqueName(ext));
      final sink = File(dest).openWrite();
      try {
        await sink.addStream(f.readAsByteStream());
      } finally {
        await sink.close();
      }
      out.add(dest);
    }
    return out;
  }

  /// Cắt lại thủ công (chỉ di động). Trả về đường dẫn ảnh mới, `null` nếu huỷ.
  Future<String?> cropManually(String path) async {
    if (!PlatformSupport.supportsCameraAndCrop) return null;
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      uiSettings: [
        AndroidUiSettings(toolbarTitle: 'Cắt trang'),
        IOSUiSettings(title: 'Cắt trang'),
      ],
    );
    if (cropped == null) return null;
    final work = await _work();
    final dest = p.join(work.path, _uniqueName('.jpg'));
    await File(cropped.path).copy(dest);
    return dest;
  }

  Future<List<String>> _copyToWork(List<String> paths) async {
    final work = await _work();
    final out = <String>[];
    for (final src in paths) {
      final dest = p.join(work.path, _uniqueName(p.extension(src)));
      await File(src).copy(dest);
      out.add(dest);
    }
    return out;
  }

  /// Tạo ảnh xem trước đã áp bộ lọc + xoay.
  Future<String> renderPreview(
    String originalPath,
    ScanFilter filter,
    int quarterTurns, {
    int brightness = 0,
    double contrast = 1.0,
  }) async {
    final work = await _work();
    return compute(
      processScanImage,
      ScanProcessRequest(
        inputPath: originalPath,
        outputPath: p.join(work.path, 'pv_${_uniqueName('.jpg')}'),
        filterIndex: filter.index,
        quarterTurns: quarterTurns,
        maxSide: previewMaxSide,
        quality: 80,
        brightness: brightness,
        contrast: contrast,
      ),
    );
  }

  /// Xuất toàn bộ trang thành 1 file PDF trong thư mục của app.
  Future<String> exportPdf(
    List<ScanPageSpec> pages, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (pages.isEmpty) throw const AppException('Chưa có trang nào để xuất');
    final work = await _work();
    final processed = <String>[];
    try {
      for (var i = 0; i < pages.length; i++) {
        final s = pages[i];
        processed.add(await compute(
          processScanImage,
          ScanProcessRequest(
            inputPath: s.originalPath,
            outputPath: p.join(work.path, 'ex_${_uniqueName('.jpg')}'),
            filterIndex: s.filter.index,
            quarterTurns: s.quarterTurns,
            maxSide: exportMaxSide,
            quality: 88,
            brightness: s.brightness,
            contrast: s.contrast,
          ),
        ));
        onProgress?.call(i + 1, pages.length);
      }
      final dir = outputDir ?? await FileUtils.outputDirectory();
      await dir.create(recursive: true);
      final out = p.join(dir.path, FileUtils.timestampedName('Scan'));
      return await compute(
          _buildPdf, ScanPdfRequest(imagePaths: processed, outputPath: out));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Không tạo được file PDF từ ảnh quét');
    } finally {
      for (final f in processed) {
        try {
          File(f).deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Lưu từng trang thành ảnh JPG trong thư mục của app.
  Future<List<String>> exportImages(
    List<ScanPageSpec> pages, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (pages.isEmpty) throw const AppException('Chưa có trang nào để xuất');
    final dir = outputDir ?? await FileUtils.outputDirectory();
    await dir.create(recursive: true);
    final stamp = FileUtils.timestampedName('Scan').replaceAll('.pdf', '');
    final out = <String>[];
    try {
      for (var i = 0; i < pages.length; i++) {
        final s = pages[i];
        out.add(await compute(
          processScanImage,
          ScanProcessRequest(
            inputPath: s.originalPath,
            outputPath: p.join(dir.path, '${stamp}_${i + 1}.jpg'),
            filterIndex: s.filter.index,
            quarterTurns: s.quarterTurns,
            maxSide: exportMaxSide,
            quality: 90,
            brightness: s.brightness,
            contrast: s.contrast,
          ),
        ));
        onProgress?.call(i + 1, pages.length);
      }
      return out;
    } catch (_) {
      throw const AppException('Không lưu được ảnh');
    }
  }

  /// Ảnh độ phân giải cao (xám, tăng tương phản) để nhận dạng chữ.
  Future<String> renderForOcr(ScanPageSpec s) async {
    final work = await _work();
    return compute(
      processScanImage,
      ScanProcessRequest(
        inputPath: s.originalPath,
        outputPath: p.join(work.path, 'ocr_${_uniqueName('.jpg')}'),
        filterIndex: ScanFilter.grayscale.index,
        quarterTurns: s.quarterTurns,
        maxSide: 2000,
        quality: 90,
      ),
    );
  }

  /// Xoá ảnh tạm của phiên quét.
  Future<void> clearWork() async {
    final dir = workDir ??
        Directory(p.join((await getTemporaryDirectory()).path, 'scan_work'));
    if (await dir.exists()) await dir.delete(recursive: true);
    if (PlatformSupport.supportsCameraAndCrop) {
      try {
        await CunningDocumentScanner.cleanCache();
      } catch (_) {}
    }
  }
}

Future<String> _buildPdf(ScanPdfRequest r) => buildScanPdf(r);

/// Mô tả 1 trang cần xuất.
class ScanPageSpec {
  const ScanPageSpec(
    this.originalPath,
    this.filter,
    this.quarterTurns, {
    this.brightness = 0,
    this.contrast = 1.0,
  });
  final String originalPath;
  final ScanFilter filter;
  final int quarterTurns;
  final int brightness;
  final double contrast;
}
