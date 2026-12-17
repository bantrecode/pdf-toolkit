import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../data/signature_ink.dart';
import '../data/signature_repository.dart';

const _inks = <(String, int)>[
  ('Đen', 0xFF111111),
  ('Xanh bút bi', 0xFF0033CC),
  ('Đỏ', 0xFFD32F2F),
];

/// Màn hình vẽ chữ ký: nét thanh/đậm theo tốc độ vuốt, hoàn tác, xoá, lưu PNG.
/// Trả về [SavedSignature] khi lưu xong.
class SignaturePadScreen extends ConsumerStatefulWidget {
  const SignaturePadScreen({super.key});

  @override
  ConsumerState<SignaturePadScreen> createState() => _SignaturePadScreenState();
}

class _SignaturePadScreenState extends ConsumerState<SignaturePadScreen> {
  final List<InkStroke> _strokes = [];
  final Stopwatch _clock = Stopwatch()..start();
  final GlobalKey _padKey = GlobalKey();
  int _color = _inks.first.$2;
  double _width = 3.5;
  bool _saving = false;

  void _start(Offset p) => setState(() {
    _strokes.add(
      InkStroke(
        colorValue: _color,
        baseWidth: _width,
        points: [InkPoint(p.dx, p.dy, _clock.elapsedMilliseconds)],
      ),
    );
  });

  void _extend(Offset p) {
    if (_strokes.isEmpty) return;
    setState(
      () => _strokes.last.points.add(
        InkPoint(p.dx, p.dy, _clock.elapsedMilliseconds),
      ),
    );
  }

  Future<void> _save() async {
    final box = _padKey.currentContext?.size;
    if (box == null || _strokes.isEmpty) return;
    setState(() => _saving = true);
    final png = await compute(
      renderInkPng,
      InkRenderRequest(
        strokes: [for (final s in _strokes) InkRenderRequest.pack(s)],
        width: box.width.ceil(),
        height: box.height.ceil(),
      ),
    );
    if (png == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    final saved = await ref.read(signatureRepositoryProvider).save(png);
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vẽ chữ ký'),
        actions: [
          IconButton(
            tooltip: 'Hoàn tác nét vừa vẽ',
            icon: const Icon(Icons.undo),
            onPressed: _strokes.isEmpty
                ? null
                : () => setState(_strokes.removeLast),
          ),
          IconButton(
            tooltip: 'Xoá làm lại',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black26),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: GestureDetector(
                    key: _padKey,
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) => _start(d.localPosition),
                    onPanUpdate: (d) => _extend(d.localPosition),
                    child: CustomPaint(
                      painter: InkPainter(_strokes),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (name, value) in _inks)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Tooltip(
                      message: name,
                      child: GestureDetector(
                        onTap: () => setState(() => _color = value),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(value),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == value
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.black26,
                              width: _color == value ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                const Icon(Icons.line_weight, size: 20),
                Expanded(
                  child: Slider(
                    min: 1.5,
                    max: 9,
                    value: _width,
                    onChanged: (v) => setState(() => _width = v),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _strokes.isEmpty || _saving ? null : _save,
                icon: const Icon(Icons.check),
                label: Text(_saving ? 'Đang lưu...' : 'Lưu chữ ký'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vẽ các nét bằng đúng dữ liệu mà bộ xuất PNG dùng ([inkSamples]).
class InkPainter extends CustomPainter {
  InkPainter(this.strokes);
  final List<InkStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    // Đường gạch chân gợi ý.
    final guide = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(16, size.height * 0.72),
      Offset(size.width - 16, size.height * 0.72),
      guide,
    );
    for (final s in strokes) {
      final samples = inkSamples(s);
      if (samples.isEmpty) continue;
      final paint = Paint()
        ..color = Color(s.colorValue)
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      if (samples.length == 1) {
        canvas.drawCircle(
          Offset(samples[0].x, samples[0].y),
          samples[0].width / 2,
          paint,
        );
        continue;
      }
      for (var i = 1; i < samples.length; i++) {
        paint.strokeWidth = (samples[i].width + samples[i - 1].width) / 2;
        canvas.drawLine(
          Offset(samples[i - 1].x, samples[i - 1].y),
          Offset(samples[i].x, samples[i].y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(InkPainter old) => true;
}
