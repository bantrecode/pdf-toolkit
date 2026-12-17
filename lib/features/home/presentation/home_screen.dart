import 'package:flutter/material.dart';

import '../../compress_pdf/presentation/compress_pdf_screen.dart';
import '../../id_card_pdf/presentation/id_card_merge_screen.dart';
import '../../scan_document/presentation/scan_document_screen.dart';
import '../../merge_pdf/presentation/merge_pdf_screen.dart';
import '../../organize_pdf/presentation/organize_pdf_screen.dart';
import '../../pdf_tools/presentation/pdf_tools_screen.dart';
import '../../split_pdf/presentation/split_pdf_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: const Text('PDF Toolkit')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.document_scanner_outlined),
            title: const Text('Quét tài liệu'),
            subtitle: const Text('Chụp giấy tờ, tự cắt, lọc rõ nét, xuất PDF'),
            onTap: () => open(const ScanDocumentScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Ghép CCCD vào A4'),
            subtitle: const Text('2 mặt thẻ trên 1 trang, in được ngay'),
            onTap: () => open(const IdCardMergeScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.merge_type),
            title: const Text('Ghép PDF'),
            subtitle: const Text('Ghép nhiều file PDF thành một'),
            onTap: () => open(const MergePdfScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.content_cut),
            title: const Text('Tách trang PDF'),
            subtitle: const Text('Chọn các trang cần lấy ra'),
            onTap: () => open(const SplitPdfScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.view_agenda_outlined),
            title: const Text('Sắp xếp trang PDF'),
            subtitle: const Text('Đổi thứ tự, xoay, xoá trang'),
            onTap: () => open(const OrganizePdfScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.compress),
            title: const Text('Nén PDF'),
            subtitle: const Text('Giảm dung lượng file'),
            onTap: () => open(const CompressPdfScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.build_outlined),
            title: const Text('Công cụ PDF'),
            subtitle: const Text(
              'PDF → ảnh, PDF → văn bản, watermark, số trang',
            ),
            onTap: () => open(const PdfToolsScreen()),
          ),
        ],
      ),
    );
  }
}
