import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/file_utils.dart';

/// Thẻ chọn file: viền nét đứt khi chưa chọn, viền liền + tên/dung lượng khi
/// đã chọn. Chạm vào thẻ để chọn / đổi file.
class DashedFileCard extends StatelessWidget {
  const DashedFileCard({
    super.key,
    required this.onTap,
    this.fileName,
    this.fileSize,
    this.detail,
    this.emptyLabel = 'Chọn file PDF',
    this.emptyHint,
    this.icon = LucideIcons.filePlus,
  });

  final VoidCallback? onTap;
  final String? fileName;
  final int? fileSize;

  /// Dòng phụ thay cho dung lượng (ví dụ "12 trang · 1.2 MB").
  final String? detail;
  final String emptyLabel;
  final String? emptyHint;
  final IconData icon;

  bool get _has => fileName != null;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusCard);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: _has ? 'Đổi file: $fileName' : emptyLabel,
      child: CustomPaint(
        foregroundPainter: _has
            ? null
            : _DashedBorderPainter(
                color: AppColors.primary.withValues(alpha: 0.55),
                radius: AppTheme.radiusCard,
              ),
        child: Material(
          color: _has ? AppColors.surface : AppColors.blue.background,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: _has
                ? const BorderSide(color: AppColors.border)
                : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _has ? AppColors.blue.background : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _has ? LucideIcons.fileText : icon,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _has ? fileName! : emptyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _has
                              ? (detail ??
                                    (fileSize == null
                                        ? ''
                                        : FileUtils.formatSize(fileSize!)))
                              : (emptyHint ?? 'Chạm để chọn từ thiết bị'),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (_has)
                    Text(
                      'Đổi',
                      style: text.titleSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}
