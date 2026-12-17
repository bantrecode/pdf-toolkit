import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/watermark_settings.dart';
import '../application/scan_document_controller.dart';
import '../data/scan_image_processor.dart';
import 'studio_widgets.dart';

/// Dải bộ lọc: ô vuông xem trước thật của từng bộ lọc, viền xanh khi đang chọn.
class FilterPanel extends ConsumerStatefulWidget {
  const FilterPanel({super.key});

  @override
  ConsumerState<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends ConsumerState<FilterPanel> {
  Map<ScanFilter, String>? _thumbs;

  @override
  void initState() {
    super.initState();
    ref.read(scanDocumentControllerProvider.notifier).filterThumbs().then((m) {
      if (mounted) setState(() => _thumbs = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scanDocumentControllerProvider);
    final controller = ref.read(scanDocumentControllerProvider.notifier);
    final selected = state.current?.filter;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 118,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final f in ScanFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _FilterTile(
                    filter: f,
                    thumb: _thumbs?[f],
                    selected: f == selected,
                    onTap: state.busy ? null : () => controller.setFilter(f),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: state.busy || selected == null
              ? null
              : () => controller.setFilter(selected, allPages: true),
          child: const Text('Áp dụng bộ lọc này cho mọi trang'),
        ),
      ],
    );
  }
}

class _FilterTile extends StatelessWidget {
  const _FilterTile({
    required this.filter,
    required this.thumb,
    required this.selected,
    required this.onTap,
  });
  final ScanFilter filter;
  final String? thumb;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: filter.label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              Container(
                width: 78,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.studioBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? AppColors.studioAccent
                        : AppColors.studioBorder,
                    width: selected ? 3 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: thumb == null
                    ? const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Image.file(File(thumb!), fit: BoxFit.cover),
              ),
              const SizedBox(height: 4),
              Text(
                filter.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: selected
                      ? AppColors.studioAccent
                      : AppColors.studioText,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Độ sáng / tương phản với thông số phần trăm.
class AdjustPanel extends ConsumerStatefulWidget {
  const AdjustPanel({super.key});

  @override
  ConsumerState<AdjustPanel> createState() => _AdjustPanelState();
}

class _AdjustPanelState extends ConsumerState<AdjustPanel> {
  late double _brightness;
  late double _contrast;

  @override
  void initState() {
    super.initState();
    final page = ref.read(scanDocumentControllerProvider).current;
    _brightness = (page?.brightness ?? 0).toDouble();
    _contrast = page?.contrast ?? 1.0;
  }

  void _apply({bool all = false}) => ref
      .read(scanDocumentControllerProvider.notifier)
      .setAdjust(_brightness.round(), _contrast, allPages: all);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StudioSlider(
          label: 'Độ sáng',
          valueText:
              '${_brightness.round() >= 0 ? '+' : ''}${_brightness.round()}%',
          value: _brightness,
          min: -100,
          max: 100,
          divisions: 40,
          onChanged: (v) => setState(() => _brightness = v),
          onChangeEnd: (_) => _apply(),
        ),
        StudioSlider(
          label: 'Tương phản',
          valueText: '${(_contrast * 100).round()}%',
          value: _contrast,
          min: 0.5,
          max: 2.0,
          divisions: 30,
          onChanged: (v) => setState(() => _contrast = v),
          onChangeEnd: (_) => _apply(),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    _brightness = 0;
                    _contrast = 1.0;
                  });
                  _apply();
                },
                child: const Text('Đặt lại'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  _apply(all: true);
                  Navigator.of(context).pop();
                },
                child: const Text('Áp dụng mọi trang'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bật/tắt và chỉnh dấu chữ sẽ đóng lên mọi trang khi xuất.
class WatermarkPanel extends ConsumerWidget {
  const WatermarkPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scanDocumentControllerProvider);
    final controller = ref.read(scanDocumentControllerProvider.notifier);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Đóng dấu chống giả mạo'),
            subtitle: const Text('Áp dụng cho mọi trang khi xuất PDF / JPG'),
            value: state.watermarkOn,
            onChanged: controller.setWatermarkOn,
          ),
          if (state.watermarkOn)
            WatermarkSettings(
              value: state.watermark,
              onChanged: controller.setWatermark,
              previewAspect: 595 / 300,
              previewWidthPt: 595,
            ),
        ],
      ),
    );
  }
}
