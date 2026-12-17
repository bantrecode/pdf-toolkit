import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../compress_pdf/presentation/compress_pdf_screen.dart';
import '../../id_card_pdf/presentation/id_card_merge_screen.dart';
import '../../merge_pdf/presentation/merge_pdf_screen.dart';
import '../../organize_pdf/presentation/organize_pdf_screen.dart';
import '../../pdf_tools/presentation/pdf_tools_screen.dart';
import '../../scan_document/presentation/scan_document_screen.dart';
import '../../split_pdf/presentation/split_pdf_screen.dart';

/// Một công cụ trong lưới.
class ToolEntry {
  const ToolEntry(this.icon, this.label, this.colors, this.builder);
  final IconData icon;
  final String label;
  final PastelPair colors;
  final WidgetBuilder builder;

  void open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: builder));
}

ToolEntry get toolScan => ToolEntry(
  LucideIcons.scanLine,
  'Quét tài liệu',
  AppColors.blue,
  (_) => const ScanDocumentScreen(),
);
ToolEntry get toolIdCard => ToolEntry(
  LucideIcons.idCard,
  'Ghép CCCD',
  AppColors.teal,
  (_) => const IdCardMergeScreen(),
);
ToolEntry get toolMerge => ToolEntry(
  LucideIcons.combine,
  'Gộp PDF',
  AppColors.blue,
  (_) => const MergePdfScreen(),
);
ToolEntry get toolSplit => ToolEntry(
  LucideIcons.scissors,
  'Tách PDF',
  AppColors.orange,
  (_) => const SplitPdfScreen(),
);
ToolEntry get toolCompress => ToolEntry(
  LucideIcons.shrink,
  'Nén PDF',
  AppColors.purple,
  (_) => const CompressPdfScreen(),
);
ToolEntry get toolOrganize => ToolEntry(
  LucideIcons.layoutGrid,
  'Sắp xếp trang',
  AppColors.teal,
  (_) => const OrganizePdfScreen(),
);
ToolEntry get toolImagesToPdf => ToolEntry(
  LucideIcons.image,
  'Ảnh sang PDF',
  AppColors.orange,
  (_) => const ScanDocumentScreen(),
);
ToolEntry get toolWatermark => ToolEntry(
  LucideIcons.stamp,
  'Đóng dấu',
  AppColors.purple,
  (_) => const PdfToolsScreen(),
);
ToolEntry get toolSign => ToolEntry(
  LucideIcons.penLine,
  'Ký tên',
  AppColors.blue,
  (_) => const PdfToolsScreen(),
);
ToolEntry get toolOcr => ToolEntry(
  LucideIcons.textSelect,
  'Trích chữ OCR',
  AppColors.teal,
  (_) => const ScanDocumentScreen(),
);
ToolEntry get toolPdfTools => ToolEntry(
  LucideIcons.wrench,
  'Công cụ PDF',
  AppColors.orange,
  (_) => const PdfToolsScreen(),
);

/// 8 công cụ nhanh ở Trang chủ.
List<ToolEntry> get quickTools => [
  toolMerge,
  toolSplit,
  toolCompress,
  toolIdCard,
  toolImagesToPdf,
  toolWatermark,
  toolSign,
  toolOcr,
];

/// Toàn bộ công cụ (tab Công cụ).
List<ToolEntry> get allTools => [
  toolScan,
  toolIdCard,
  toolImagesToPdf,
  toolOcr,
  toolMerge,
  toolSplit,
  toolCompress,
  toolOrganize,
  toolWatermark,
  toolSign,
  toolPdfTools,
];
