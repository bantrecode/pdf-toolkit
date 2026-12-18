import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../application/recent_files_provider.dart';
import '../../app_update/application/app_update_provider.dart';
import '../../app_update/presentation/update_sheet.dart';
import 'files_tab.dart';
import 'home_tab.dart';
import 'tools_catalog.dart';
import 'tools_tab.dart';

/// Khung chính: 3 tab Trang chủ / Tài liệu / Công cụ.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(updateServiceProvider).cleanup();
      if (!mounted) return;
      await runUpdateCheck(context, ref);
    });
  }

  void _go(int i) {
    setState(() => _index = i);
    if (i != 2) ref.invalidate(recentFilesProvider);
  }

  Future<void> _openScan() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: toolScan.builder));
    // Quay lại: có thể đã xuất file mới.
    ref.invalidate(recentFilesProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Màn hình rộng (Windows/máy tính bảng): giới hạn bề rộng nội dung cho dễ nhìn.
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: IndexedStack(
            index: _index,
            children: [
              HomeTab(onSeeAllFiles: () => _go(1)),
              FilesTab(onScan: _openScan),
              const ToolsTab(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.house),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.folder),
            label: 'Tài liệu',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.layoutGrid),
            label: 'Công cụ',
          ),
        ],
      ),
    );
  }
}
