import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

/// Xem trước một file PDF cục bộ.
class PdfViewerScreen extends StatelessWidget {
  const PdfViewerScreen({
    super.key,
    required this.path,
    this.title = 'Xem trước',
  });

  final String path;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Chia sẻ / Lưu',
            onPressed: () =>
                SharePlus.instance.share(ShareParams(files: [XFile(path)])),
          ),
        ],
      ),
      body: PdfViewer.file(path),
    );
  }
}
