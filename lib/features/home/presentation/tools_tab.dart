import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/tool_grid_item.dart';
import '../application/tools_provider.dart';

/// Tab "Công cụ": toàn bộ tính năng dạng lưới.
class ToolsTab extends ConsumerWidget {
  const ToolsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                'Công cụ',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.95,
              ),
              delegate: SliverChildListDelegate([
                for (final t in ref.watch(allToolsProvider))
                  ToolGridItem(
                    icon: t.icon,
                    label: t.label,
                    colors: t.colors,
                    badge: t.badge,
                    onTap: () => t.open(context),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
