import '../features/signature/data/signature_repository.dart';
import '../features/remote_config/application/remote_config_provider.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/merge_pdf/data/pdf_merge_service.dart';
import '../features/compress_pdf/data/pdf_compress_service.dart';
import '../features/id_card_pdf/data/id_card_image_service.dart';
import '../features/id_card_pdf/data/id_card_pdf_service.dart';
import '../features/pdf_tools/data/pdf_tools_service.dart';
import '../features/split_pdf/data/pdf_split_service.dart';
import '../features/unlock/application/unlock_controller.dart';

import '../features/scan_document/data/document_scan_service.dart';
import '../features/scan_document/data/ocr_service.dart';
import '../services/ad_service.dart';
import '../services/connectivity_service.dart';
import '../services/storage_service.dart';
import '../services/unlock_manager_service.dart';

/// Phải được override trong main() sau khi khởi tạo SharedPreferences.
final storageServiceProvider = Provider<StorageService>(
  (ref) =>
      throw UnimplementedError('storageServiceProvider chưa được override'),
);

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityService(),
);

final unlockManagerProvider = Provider<UnlockManagerService>(
  (ref) => UnlockManagerService(
    ref.watch(storageServiceProvider),
    unlockDuration: () => ref.read(remoteConfigProvider).unlockDuration,
  ),
);

final adServiceProvider = Provider<AdService>((ref) {
  final service = AdService(ref.watch(connectivityServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});

final unlockControllerProvider = Provider<UnlockController>(
  (ref) => UnlockController(
    ref.watch(unlockManagerProvider),
    ref.watch(adServiceProvider),
    ref.watch(connectivityServiceProvider),
    fullAccess: () => ref.read(fullAccessProvider),
  ),
);

final pdfMergeServiceProvider = Provider<PdfMergeService>(
  (ref) => PdfMergeService(),
);

final pdfSplitServiceProvider = Provider<PdfSplitService>(
  (ref) => PdfSplitService(),
);

final pdfCompressServiceProvider = Provider<PdfCompressService>(
  (ref) => PdfCompressService(),
);

final idCardPdfServiceProvider = Provider<IdCardPdfService>(
  (ref) => IdCardPdfService(),
);

final idCardImageServiceProvider = Provider<IdCardImageService>(
  (ref) => IdCardImageService(),
);

final ocrServiceProvider = Provider<OcrService>((ref) => OcrService());

final documentScanServiceProvider = Provider<DocumentScanService>(
  (ref) => DocumentScanService(),
);

final signatureRepositoryProvider = Provider<SignatureRepository>(
  (ref) => SignatureRepository(),
);

final pdfToolsServiceProvider = Provider<PdfToolsService>(
  (ref) => PdfToolsService(),
);
