import 'dart:io';

import 'package:flutter/material.dart';

import '../data/perspective_warp.dart';

/// Căn 4 góc thủ công (cắt phối cảnh): kéo 4 chấm tròn vào 4 góc tờ giấy.
/// Trả về [Quad] (8 số chuẩn hoá, thứ tự TL, TR, BR, BL), `null` nếu huỷ.
class ScanPerspectiveScreen extends StatefulWidget {
  const ScanPerspectiveScreen({super.key, required this.basePath});

  /// Ảnh trang đã xoay đúng chiều (chưa áp bộ lọc).
  final String basePath;

  @override
  State<ScanPerspectiveScreen> createState() => _ScanPerspectiveScreenState();
}

class _ScanPerspectiveScreenState extends State<ScanPerspectiveScreen> {
  Quad _quad = defaultQuad();
  double? _aspect;

  @override
  void initState() {
    super.initState();
    _loadSize();
  }

  Future<void> _loadSize() async {
    final image = await decodeImageFromList(
      await File(widget.basePath).readAsBytes(),
    );
    final aspect = image.width / image.height;
    image.dispose();
    if (mounted) setState(() => _aspect = aspect);
  }

  void _drag(int corner, Offset delta, Size box) {
    final q = [..._quad];
    q[corner * 2] = (q[corner * 2] + delta.dx / box.width).clamp(0.0, 1.0);
    q[corner * 2 + 1] = (q[corner * 2 + 1] + delta.dy / box.height).clamp(
      0.0,
      1.0,
    );
    setState(() => _quad = q);
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _aspect;
    final valid = isConvexQuad(_quad);
    return Scaffold(
      backgroundColor: Colors.grey.shade900,
      appBar: AppBar(
        title: const Text('Căn 4 góc'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Đặt lại',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => setState(() => _quad = defaultQuad()),
          ),
          IconButton(
            tooltip: 'Xong',
            icon: const Icon(Icons.check),
            onPressed: valid ? () => Navigator.of(context).pop(_quad) : null,
          ),
        ],
      ),
      body: aspect == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: aspect,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final size = box.biggest;
                            return Stack(
                              clipBehavior: Clip.none,
                              fit: StackFit.expand,
                              children: [
                                Image.file(
                                  File(widget.basePath),
                                  fit: BoxFit.fill,
                                ),
                                CustomPaint(
                                  painter: _QuadPainter(_quad, valid),
                                ),
                                for (var i = 0; i < 4; i++)
                                  Positioned(
                                    left: _quad[i * 2] * size.width - 24,
                                    top: _quad[i * 2 + 1] * size.height - 24,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onPanUpdate: (d) =>
                                          _drag(i, d.delta, size),
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: Center(
                                          child: Container(
                                            width: 22,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.white.withValues(
                                                alpha: 0.35,
                                              ),
                                              border: Border.all(
                                                color: valid
                                                    ? Colors.lightGreenAccent
                                                    : Colors.redAccent,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SafeArea(
                    top: false,
                    child: Text(
                      valid
                          ? 'Kéo 4 chấm tròn vào 4 góc tờ giấy; trang sẽ được nắn thẳng.'
                          : 'Các góc đang bị bắt chéo, hãy kéo lại cho thành hình lồi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: valid ? Colors.white70 : Colors.redAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.quad, this.valid);

  final Quad quad;
  final bool valid;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(quad[0] * size.width, quad[1] * size.height);
    for (var i = 1; i < 4; i++) {
      path.lineTo(quad[i * 2] * size.width, quad[i * 2 + 1] * size.height);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = (valid ? Colors.lightGreenAccent : Colors.redAccent)
            .withValues(alpha: 0.12),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = valid ? Colors.lightGreenAccent : Colors.redAccent,
    );
  }

  @override
  bool shouldRepaint(_QuadPainter old) => true;
}
