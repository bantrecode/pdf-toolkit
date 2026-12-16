import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

/// Thanh kết quả: tên file + nút Mở / Chia sẻ (cũng là cách để lưu ra ngoài
/// mà không cần quyền truy cập bộ nhớ rộng).
class ResultBar extends StatelessWidget {
  const ResultBar({
    super.key,
    required this.path,
    this.title = 'Hoàn tất',
    this.subtitle,
    this.onOpen,
  });

  final String path;
  final String title;
  final String? subtitle;

  /// Mặc định mở bằng ứng dụng ngoài; có thể thay bằng màn hình xem trước.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: ListTile(
        leading: const Icon(Icons.check_circle, color: Colors.green),
        title: Text(title),
        subtitle: Text(subtitle ?? path.split(RegExp(r'[\\/]')).last),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Mở',
              onPressed: onOpen ?? () => OpenFilex.open(path),
            ),
            IconButton(
              icon: const Icon(Icons.share),
              tooltip: 'Chia sẻ / Lưu',
              onPressed: () =>
                  SharePlus.instance.share(ShareParams(files: [XFile(path)])),
            ),
          ],
        ),
      ),
    );
  }
}
