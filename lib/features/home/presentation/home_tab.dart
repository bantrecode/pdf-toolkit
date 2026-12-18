import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/tool_grid_item.dart';
import '../../../providers/providers.dart';
import '../application/recent_files_provider.dart';
import 'recent_file_tile.dart';
import '../../remote_config/application/remote_config_provider.dart';
import '../../remote_config/presentation/remote_widgets.dart';
import '../../app_update/presentation/update_sheet.dart';
import '../application/tools_provider.dart';
import 'tools_catalog.dart';

/// Tab "Trang chủ": lời chào, 2 hành động chính, công cụ nhanh, tài liệu gần đây.
class HomeTab extends ConsumerWidget {
  const HomeTab({super.key, required this.onSeeAllFiles});
  final VoidCallback onSeeAllFiles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final recent = ref.watch(recentFilesProvider);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Xin chào 👋', style: text.bodySmall),
                    Text('PDF Toolkit', style: text.headlineMedium),
                  ],
                ),
              ),
              const _AccessBadge(),
              IconButton(
                tooltip: 'Kiểm tra cập nhật',
                icon: const Icon(LucideIcons.refreshCw, size: 18),
                onPressed: () => runUpdateCheck(context, ref, manual: true),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const MaintenanceCard(),
          const HomeBanner(),
          SizedBox(
            height: 150,
            child: Row(
              children: [
                Expanded(
                  child: _HeroCard(
                    icon: LucideIcons.scanLine,
                    title: 'Quét tài liệu',
                    subtitle: 'Chụp & làm nét tự động',
                    gradient: true,
                    onTap: () => toolScan.open(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HeroCard(
                    icon: LucideIcons.idCard,
                    title: 'Quét CCCD / Thẻ',
                    subtitle: 'Ghép 2 mặt chuẩn A4',
                    gradient: false,
                    onTap: () => toolIdCard.open(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Công cụ nhanh', style: text.titleLarge),
          const SizedBox(height: 12),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 100,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.78,
            ),
            children: [
              for (final t in ref.watch(quickToolsProvider))
                ToolGridItem(
                  icon: t.icon,
                  label: t.label,
                  colors: t.colors,
                  badge: t.badge,
                  onTap: () => t.open(context),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text('Tài liệu gần đây', style: text.titleLarge)),
              TextButton(
                onPressed: onSeeAllFiles,
                child: const Text('Xem tất cả'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          recent.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => const SizedBox.shrink(),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Chưa có tài liệu. File PDF bạn xuất sẽ hiện ở đây.',
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  )
                : Column(
                    children: [
                      for (final f in list.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: RecentFileTile(file: f),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = gradient ? Colors.white : AppColors.textPrimary;
    final radius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      label: title,
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient ? AppColors.primaryGradient : null,
          color: gradient ? null : AppColors.teal.background,
          borderRadius: radius,
          border: gradient ? null : Border.all(color: AppColors.border),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: gradient
                          ? Colors.white.withValues(alpha: 0.2)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: gradient
                          ? Colors.white
                          : AppColors.teal.foreground,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: gradient
                          ? Colors.white.withValues(alpha: 0.85)
                          : AppColors.textSecondary,
                      fontSize: 12,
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

/// Huy hiệu trạng thái dùng thử / mở khoá (đọc từ UnlockManagerService).
class _AccessBadge extends ConsumerWidget {
  const _AccessBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String label;
    final IconData icon;
    if (ref.watch(fullAccessProvider)) {
      label = 'Dùng thử đầy đủ';
      icon = LucideIcons.sparkles;
    } else {
      final unlock = ref.watch(unlockManagerProvider);
      final expiry = unlock.unlockExpiry;
      if (unlock.isUnlocked && expiry != null) {
        final left = expiry.difference(DateTime.now());
        label = 'Pro còn ${left.inHours}h ${left.inMinutes % 60}p';
        icon = LucideIcons.crown;
      } else if (unlock.freeCredits > 0) {
        label = '${unlock.freeCredits} lượt miễn phí';
        icon = LucideIcons.gift;
      } else {
        label = 'Xem quảng cáo mở khoá';
        icon = LucideIcons.lock;
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.blue.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusButton),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
