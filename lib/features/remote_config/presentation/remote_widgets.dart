import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/providers.dart';
import '../application/remote_config_provider.dart';

/// Banner Trang chủ: ẩn hẳn nếu URL rỗng hoặc ảnh lỗi.
class HomeBanner extends ConsumerWidget {
  const HomeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(remoteConfigProvider);
    if (cfg.homeBannerUrl.isEmpty) return const SizedBox.shrink();
    final link = cfg.homeBannerLink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: GestureDetector(
          onTap: link.isEmpty
              ? null
              : () => launchUrl(
                  Uri.parse(link),
                  mode: LaunchMode.externalApplication,
                ),
          child: CachedNetworkImage(
            imageUrl: cfg.homeBannerUrl,
            width: double.infinity,
            fit: BoxFit.fitWidth,
            placeholder: (_, _) => const SizedBox.shrink(),
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Thẻ thông báo bảo trì / tin mới ở Trang chủ (có thể ẩn, nhớ theo nội dung).
class MaintenanceCard extends ConsumerStatefulWidget {
  const MaintenanceCard({super.key});

  @override
  ConsumerState<MaintenanceCard> createState() => _MaintenanceCardState();
}

class _MaintenanceCardState extends ConsumerState<MaintenanceCard> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(remoteConfigProvider);
    if (!cfg.hasMaintenance || cfg.maintenanceBlocking || _hidden) {
      return const SizedBox.shrink();
    }
    final storage = ref.read(storageServiceProvider);
    if (storage.getString(PrefsKeys.dismissedMaintenance) ==
        cfg.maintenanceMessage) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: BoxDecoration(
          color: AppColors.orange.background,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(
            color: AppColors.orange.foreground.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.info, color: AppColors.orange.foreground),
            const SizedBox(width: 10),
            Expanded(child: Text(cfg.maintenanceMessage)),
            IconButton(
              tooltip: 'Ẩn',
              icon: const Icon(LucideIcons.x, size: 18),
              onPressed: () async {
                await storage.setString(
                  PrefsKeys.dismissedMaintenance,
                  cfg.maintenanceMessage,
                );
                if (mounted) setState(() => _hidden = true);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Phủ màn hình chặn dùng app khi `maintenance_blocking` bật.
class MaintenanceGate extends ConsumerWidget {
  const MaintenanceGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(remoteConfigProvider);
    final blocked = cfg.hasMaintenance && cfg.maintenanceBlocking;
    return Stack(
      children: [
        child,
        if (blocked)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.background,
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.wrench,
                          size: 48,
                          color: AppColors.orange.foreground,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          cfg.maintenanceMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            decoration: TextDecoration.none,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),
                        OutlinedButton(
                          onPressed: () => ref
                              .read(remoteConfigProvider.notifier)
                              .refresh(force: true),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
