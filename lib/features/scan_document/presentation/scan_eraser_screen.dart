import 'dart:io';

import 'package:flutter/material.dart';

import '../data/scan_eraser.dart';

/// Màn hình "Bút xoá": tô ngón tay lên vết mực, chữ viết tay, vết bẩn; mỗi
/// nét thả tay sẽ được lấp bằng màu nền giấy xung quanh (xem [eraseStrokes]).
///
/// Trả về danh sách nét (toạ độ chuẩn hoá) khi bấm xong, `null` nếu huỷ.
/// [render] xoá thử trên ảnh nền nhỏ [basePath] để xem trước kết quả.
class ScanEraserScreen extends StatefulWidget {
  const ScanEraserScreen({
    super.key,
    required this.basePath,
    required this.render,
  });

  final String basePath;
  final Future<String> Function(List<EraseStroke> strokes) render;

  @override
  State<ScanEraserScreen> createState() => _ScanEraserScreenState();
}

class _ScanEraserScreenState extends State<ScanEraserScreen> {
  final List<EraseStroke> _strokes = [];
  List<double> _current = [];
  double _radius = 0.02; // theo chiều rộng ảnh
  bool _draw = true;
  bool _sizing = false; // đang kéo thanh cỡ bút: hiện vòng minh hoạ

  double? _aspect;
  String? _resultPath;
  int _applied = 0; // số nét đã nằm trong ảnh kết quả
  bool _processing = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _loadSize();
  }

  Future<void> _loadSize() async {
    final bytes = await File(widget.basePath).readAsBytes();
    final image = await decodeImageFromList(bytes);
    final aspect = image.width / image.height;
    image.dispose();
    if (mounted) setState(() => _aspect = aspect);
  }

  Offset _norm(Offset p, Size box) => Offset(
    (p.dx / box.width).clamp(0.0, 1.0),
    (p.dy / box.height).clamp(0.0, 1.0),
  );

  void _start(Offset p, Size box) {
    final n = _norm(p, box);
    setState(() => _current = [n.dx, n.dy]);
  }

  void _move(Offset p, Size box) {
    final n = _norm(p, box);
    setState(() => _current = [..._current, n.dx, n.dy]);
  }

  void _end() {
    if (_current.length < 2) return;
    setState(() {
      _strokes.add(EraseStroke(List.unmodifiable(_current), _radius));
      _current = [];
    });
    _apply();
  }

  /// Dựng lại ảnh xem trước từ ảnh nền với toàn bộ nét. Nét vẽ khi đang xử lý
  /// được gom lại và chạy thêm một vòng sau đó.
  Future<void> _apply() async {
    if (_processing) {
      _dirty = true;
      return;
    }
    setState(() => _processing = true);
    try {
      do {
        _dirty = false;
        final snapshot = List<EraseStroke>.of(_strokes);
        if (snapshot.isEmpty) {
          if (mounted) {
            setState(() {
              _resultPath = null;
              _applied = 0;
            });
          }
          continue;
        }
        final path = await widget.render(snapshot);
        if (!mounted) return;
        final old = _resultPath;
        setState(() {
          _resultPath = path;
          _applied = snapshot.length;
        });
        if (old != null) {
          try {
            File(old).deleteSync();
          } catch (_) {}
        }
      } while (_dirty);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không xem trước được vùng xoá')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() => _strokes.removeLast());
    _apply();
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _aspect;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bút xoá'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Hoàn tác nét cuối',
            icon: const Icon(Icons.undo),
            onPressed: _strokes.isEmpty ? null : _undo,
          ),
          IconButton(
            tooltip: 'Xong',
            icon: const Icon(Icons.check),
            onPressed: () => Navigator.of(context)
                .pop(_strokes.isEmpty ? null : List<EraseStroke>.of(_strokes)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: aspect == null
                ? const Center(child: CircularProgressIndicator())
                : InteractiveViewer(
                    minScale: 1,
                    maxScale: 8,
                    panEnabled: !_draw,
                    scaleEnabled: !_draw,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: aspect,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final size = box.biggest;
                            return GestureDetector(
                              onPanStart: _draw
                                  ? (d) => _start(d.localPosition, size)
                                  : null,
                              onPanUpdate: _draw
                                  ? (d) => _move(d.localPosition, size)
                                  : null,
                              onPanEnd: _draw ? (_) => _end() : null,
                              onTapUp: _draw
                                  ? (d) {
                                      _start(d.localPosition, size);
                                      _end();
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(
                                    File(_resultPath ?? widget.basePath),
                                    fit: BoxFit.fill,
                                    gaplessPlayback: true,
                                  ),
                                  CustomPaint(
                                    painter: _StrokePainter(
                                      pending: [
                                        ..._strokes.skip(_applied),
                                        if (_current.length >= 2)
                                          EraseStroke(_current, _radius),
                                      ],
                                    ),
                                  ),
                                  if (_sizing)
                                    Center(
                                      child: IgnorePointer(
                                        child: Container(
                                          width: _radius * 2 * size.width,
                                          height: _radius * 2 * size.width,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.redAccent.withValues(
                                              alpha: 0.35,
                                            ),
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_processing)
                                    const Positioned(
                                      top: 8,
                                      right: 8,
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.brush),
                              label: Text('Tô xoá'),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icon(Icons.zoom_out_map),
                              label: Text('Phóng / kéo'),
                            ),
                          ],
                          selected: {_draw},
                          onSelectionChanged: (s) =>
                              setState(() => _draw = s.first),
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: _strokes.isEmpty ? null : _undo,
                          icon: const Icon(Icons.undo, size: 18),
                          label: const Text('Hoàn tác'),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Cỡ bút'),
                        Expanded(
                          child: Slider(
                            value: _radius,
                            min: 0.005,
                            max: 0.06,
                            onChangeStart: (_) =>
                                setState(() => _sizing = true),
                            onChangeEnd: (_) => setState(() => _sizing = false),
                            onChanged: (v) => setState(() => _radius = v),
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          child: Center(
                            child: Container(
                              width: 6 + _radius * 400,
                              height: 6 + _radius * 400,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.redAccent.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Tô lên chữ/vết cần xoá rồi thả tay: vùng đó được lấp bằng màu giấy xung quanh.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vẽ các nét chưa có trong ảnh kết quả (đang vẽ / đang chờ xử lý).
class _StrokePainter extends CustomPainter {
  _StrokePainter({required this.pending});

  final List<EraseStroke> pending;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in pending) {
      final paint = Paint()
        ..color = Colors.redAccent.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.radius * 2 * size.width;
      final p = s.points;
      if (p.length == 2) {
        canvas.drawCircle(
          Offset(p[0] * size.width, p[1] * size.height),
          s.radius * size.width,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(p[0] * size.width, p[1] * size.height);
      for (var i = 2; i + 1 < p.length; i += 2) {
        path.lineTo(p[i] * size.width, p[i + 1] * size.height);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}
