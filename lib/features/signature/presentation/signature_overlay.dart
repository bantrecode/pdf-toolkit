import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/utils/signature_placement.dart';

/// Lớp phủ chữ ký tương tác trên 1 trang hiển thị trong khung [boxSize].
///
/// - Kéo 1 ngón: di chuyển. Chụm/xoè 2 ngón: phóng to/thu nhỏ và xoay.
/// - Kéo núm ở góc dưới phải: đổi kích thước. Chạm dấu X: xoá.
/// Mọi giá trị trả ra đều ở toạ độ chuẩn hoá (0..1) của trang.
class SignatureOverlay extends StatefulWidget {
  const SignatureOverlay({
    super.key,
    required this.placement,
    required this.boxSize,
    required this.onChanged,
    required this.onDelete,
    this.selected = true,
    this.onTap,
  });

  final SignaturePlacement placement;
  final Size boxSize;
  final ValueChanged<SignaturePlacement> onChanged;
  final VoidCallback onDelete;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<SignatureOverlay> createState() => _SignatureOverlayState();
}

class _SignatureOverlayState extends State<SignatureOverlay> {
  late SignaturePlacement _start;

  SignaturePlacement get _p => widget.placement;

  @override
  Widget build(BuildContext context) {
    final px = placementToPixels(_p, widget.boxSize);
    const pad = 14.0; // vùng đệm cho núm tròn
    return Positioned(
      left: px.center.dx - px.width / 2 - pad,
      top: px.center.dy - px.height / 2 - pad,
      width: px.width + pad * 2,
      height: px.height + pad * 2,
      child: Transform.rotate(
        angle: _p.rotation,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                onScaleStart: (_) => _start = _p,
                onScaleUpdate: (d) {
                  widget.onChanged(
                    _start.copyWith(
                      cx: _p.cx + d.focalPointDelta.dx / widget.boxSize.width,
                      cy: _p.cy + d.focalPointDelta.dy / widget.boxSize.height,
                      width: _start.width * d.scale,
                      rotation: _start.rotation + d.rotation,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(pad),
                  child: DecoratedBox(
                    decoration: widget.selected
                        ? BoxDecoration(
                            border: Border.all(
                              color: Theme.of(context).colorScheme.primary,
                              width: 1.5,
                            ),
                          )
                        : const BoxDecoration(),
                    child: Image.file(
                      File(_p.path),
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.selected) ...[
              Positioned(
                left: 0,
                top: 0,
                child: GestureDetector(
                  onTap: widget.onDelete,
                  child: const _Knob(icon: Icons.close, color: Colors.red),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onPanStart: (_) => _start = _p,
                  onPanUpdate: (d) {
                    // Đưa độ dời trên màn hình về hệ trục của khung đã xoay.
                    final c = math.cos(-_p.rotation);
                    final s = math.sin(-_p.rotation);
                    final lx = d.delta.dx * c - d.delta.dy * s;
                    final ly = d.delta.dx * s + d.delta.dy * c;
                    final growPx = (lx + ly / math.max(0.05, _p.aspect)) / 2;
                    widget.onChanged(
                      _p.copyWith(
                        width: _p.width + growPx / widget.boxSize.width,
                      ),
                    );
                  },
                  child: const _Knob(
                    icon: Icons.open_in_full,
                    color: Colors.blue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Knob extends StatelessWidget {
  const _Knob({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Icon(icon, size: 16, color: Colors.white),
  );
}
