import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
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
  int? _active; // góc đang kéo (hiện kính lúp)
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
                                      onPanStart: (_) =>
                                          setState(() => _active = i),
                                      onPanEnd: (_) =>
                                          setState(() => _active = null),
                                      onPanCancel: () =>
                                          setState(() => _active = null),
                                      onPanUpdate: (d) =>
                                          _drag(i, d.delta, size),
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: CustomPaint(
                                          painter: _CrosshairPainter(
                                            valid
                                                ? AppColors.studioAccent
                                                : const Color(0xFFF87171),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_active != null)
                                  _Magnifier(
                                    imagePath: widget.basePath,
                                    quad: _quad,
                                    corner: _active!,
                                    box: size,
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

/// Vòng tròn tâm ngắm: viền tối bên ngoài + vòng sáng + dấu thập, nhìn rõ trên
/// mọi nền giấy.
class _CrosshairPainter extends CustomPainter {
  _CrosshairPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.black.withValues(alpha: 0.7)
      ..strokeWidth = 5.5;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 2.8;
    canvas.drawCircle(c, 15, dark);
    canvas.drawCircle(c, 15, ring);
    for (final d in const [Offset(1, 0), Offset(0, 1)]) {
      final a = c - d * 22;
      final b = c + d * 22;
      canvas.drawLine(a, b, dark..strokeWidth = 4);
      canvas.drawLine(a, b, ring..strokeWidth = 1.6);
    }
    canvas.drawCircle(c, 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CrosshairPainter old) => old.color != color;
}

/// Kính lúp phóng to vùng quanh góc đang kéo, đặt ở góc trên đối diện.
class _Magnifier extends StatelessWidget {
  const _Magnifier({
    required this.imagePath,
    required this.quad,
    required this.corner,
    required this.box,
  });

  final String imagePath;
  final Quad quad;
  final int corner;
  final Size box;

  static const double _size = 112;

  @override
  Widget build(BuildContext context) {
    final x = quad[corner * 2] * box.width;
    final y = quad[corner * 2 + 1] * box.height;
    // Đặt kính lúp ở nửa trên, phía đối diện với ngón tay.
    final onLeft = x > box.width / 2;
    final cx = onLeft ? _size / 2 + 8 : box.width - _size / 2 - 8;
    final cy = _size / 2 + 8;
    return Positioned(
      left: cx - _size / 2,
      top: cy - _size / 2,
      child: IgnorePointer(
        child: RawMagnifier(
          size: const Size(_size, _size),
          magnificationScale: 2.6,
          focalPointOffset: Offset(x - cx, y - cy),
          decoration: const MagnifierDecoration(
            shape: CircleBorder(
              side: BorderSide(color: AppColors.studioAccent, width: 3),
            ),
            shadows: [BoxShadow(color: Colors.black54, blurRadius: 10)],
          ),
        ),
      ),
    );
  }
}
