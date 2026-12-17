import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Thẻ hoàn thành: tên file + nút Mở / Chia sẻ (cũng là cách để lưu ra ngoài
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
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.circleCheck,
                color: AppColors.success,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Text(
              subtitle ?? path.split(RegExp(r'[\\/]')).last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpen ?? () => OpenFilex.open(path),
                  icon: const Icon(LucideIcons.externalLink, size: 18),
                  label: const Text('Mở'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(files: [XFile(path)]),
                  ),
                  icon: const Icon(LucideIcons.share2, size: 18),
                  label: const Text('Chia sẻ / Lưu'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
