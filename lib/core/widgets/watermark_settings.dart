import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/watermark.dart';

/// Bảng chỉnh watermark: chữ, màu, độ mờ, cỡ chữ, góc xoay, kiểu đặt.
/// Có ô xem trước vẽ bằng Flutter, gần đúng với kết quả trong PDF.
class WatermarkSettings extends StatefulWidget {
  const WatermarkSettings({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.previewAspect = 85.6 / 54,
    this.previewWidthPt = 242.6,
  });

  final WatermarkOptions value;
  final ValueChanged<WatermarkOptions> onChanged;
  final bool enabled;

  /// Khung xem trước: tỷ lệ rộng/cao và bề rộng thật (pt) của vùng được đóng dấu
  /// (mặc định = thẻ 85.6mm; trang A4 là 595pt).
  final double previewAspect;
  final double previewWidthPt;

  @override
  State<WatermarkSettings> createState() => _WatermarkSettingsState();
}

class _WatermarkSettingsState extends State<WatermarkSettings> {
  static const _presets = ['CHỈ DÙNG ĐỂ ĐỐI CHIẾU', 'BẢN SAO', 'COPY'];
  static const _colors = [
    0xFFD32F2F, // đỏ
    0xFF1565C0, // xanh dương
    0xFF2E7D32, // xanh lá
    0xFF616161, // xám
    0xFF000000, // đen
  ];

  late final TextEditingController _text = TextEditingController(
    text: widget.value.text,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  WatermarkOptions get _v => widget.value;

  void _set(WatermarkOptions v) => widget.onChanged(v);

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _text,
          enabled: on,
          decoration: const InputDecoration(
            labelText: 'Nội dung dấu',
            border: OutlineInputBorder(),
          ),
          onChanged: (t) => _set(_v.copyWith(text: t)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final preset in _presets)
              ActionChip(
                label: Text(preset),
                onPressed: on
                    ? () {
                        _text.text = preset;
                        _set(_v.copyWith(text: preset));
                      }
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text('Màu'),
            const SizedBox(width: 12),
            for (final c in _colors)
              GestureDetector(
                onTap: on ? () => _set(_v.copyWith(colorValue: c)) : null,
                child: Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: _v.colorValue == c ? 3 : 1,
                      color: _v.colorValue == c
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black26,
                    ),
                  ),
                ),
              ),
          ],
        ),
        _slider(
          'Độ mờ',
          '${(_v.opacity * 100).round()}%',
          _v.opacity,
          0.05,
          1,
          on,
          (x) => _set(_v.copyWith(opacity: x)),
        ),
        _slider(
          'Cỡ chữ',
          '${_v.fontSize.round()} pt',
          _v.fontSize,
          6,
          36,
          on,
          (x) => _set(_v.copyWith(fontSize: x)),
        ),
        _slider(
          'Góc xoay',
          '${_v.angleDeg.round()}°',
          _v.angleDeg,
          -90,
          90,
          on,
          (x) => _set(_v.copyWith(angleDeg: x.roundToDouble())),
        ),
        const SizedBox(height: 4),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Lặp toàn thẻ')),
            ButtonSegment(value: false, label: Text('Ở góc')),
          ],
          selected: {_v.tiled},
          onSelectionChanged: on
              ? (s) => _set(_v.copyWith(tiled: s.first))
              : null,
        ),
        const SizedBox(height: 12),
        _Preview(
          options: _v,
          aspect: widget.previewAspect,
          widthPt: widget.previewWidthPt,
        ),
      ],
    );
  }

  Widget _slider(
    String label,
    String shown,
    double value,
    double min,
    double max,
    bool enabled,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            onChanged: enabled ? onChanged : null,
          ),
        ),
        SizedBox(width: 52, child: Text(shown, textAlign: TextAlign.end)),
      ],
    );
  }
}

/// Xem trước trên nền thẻ giả (tỷ lệ 85.6 : 54), dùng cùng bố cục lặp với PDF.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.options,
    required this.aspect,
    required this.widthPt,
  });
  final WatermarkOptions options;
  final double aspect;
  final double widthPt;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspect,
      child: LayoutBuilder(
        builder: (context, box) {
          // 1 pt PDF của vùng đóng dấu tương ứng box.maxWidth / widthPt px.
          final k = box.maxWidth / 242.6;
          final style = TextStyle(
            fontSize: options.fontSize * k,
            fontWeight: FontWeight.bold,
            color: Color(options.colorValue)
                .withValues(alpha: options.opacity.clamp(0.05, 1.0).toDouble()),
          );
          final painter = TextPainter(
            text: TextSpan(text: options.text.trim(), style: style),
            textDirection: TextDirection.ltr,
          )..layout();
          final centers = options.isEmpty
              ? const <({double x, double y})>[]
              : watermarkCenters(
                  width: box.maxWidth,
                  height: box.maxHeight,
                  tileW: painter.width,
                  tileH: painter.height,
                  tiled: options.tiled,
                );
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              color: Colors.blueGrey.shade50,
              child: Stack(
                children: [
                  for (final c in centers)
                    Positioned(
                      left: c.x - painter.width / 2,
                      top: c.y - painter.height / 2,
                      child: Transform.rotate(
                        // Flutter xoay theo chiều kim đồng hồ; PDF dương = ngược lại.
                        angle: -options.angleDeg * math.pi / 180,
                        child: Text(
                          options.text.trim(),
                          style: style,
                          softWrap: false,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
