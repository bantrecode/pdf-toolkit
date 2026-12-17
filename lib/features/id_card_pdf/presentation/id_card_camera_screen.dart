import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../application/id_card_controller.dart';
import '../data/id_card_frame_cropper.dart';

/// Màn hình chụp thẻ có khung hướng dẫn đúng tỷ lệ thẻ 85.6 x 53.98 mm.
///
/// [sides] là thứ tự các mặt cần chụp (mặc định mặt trước rồi tự chuyển sang
/// mặt sau). Khi xong, trả về danh sách đường dẫn ảnh đã cắt theo khung, cùng
/// thứ tự với [sides]; trả về `null` nếu người dùng thoát giữa chừng.
class IdCardCameraScreen extends StatefulWidget {
  const IdCardCameraScreen({
    super.key,
    this.sides = const [CardSide.front, CardSide.back],
  });

  final List<CardSide> sides;

  @override
  State<IdCardCameraScreen> createState() => _IdCardCameraScreenState();
}

class _IdCardCameraScreenState extends State<IdCardCameraScreen> {
  CameraController? _camera;
  String? _error;
  bool _busy = false;
  bool _torch = false;
  int _step = 0;
  final List<String> _shots = [];

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _init();
  }

  Future<void> _init() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'Thiết bị không có camera');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _camera = controller);
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('access');
      setState(
        () => _error = denied
            ? 'Chưa được cấp quyền camera. Hãy cấp quyền trong Cài đặt rồi thử lại.'
            : 'Không mở được camera (${e.code})',
      );
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final c = _camera;
    if (c == null) return;
    _torch = !_torch;
    try {
      await c.setFlashMode(_torch ? FlashMode.torch : FlashMode.off);
    } catch (_) {
      _torch = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _capture(Size view) async {
    final c = _camera;
    if (c == null || _busy || !c.value.isInitialized) return;
    setState(() => _busy = true);
    try {
      final shot = await c.takePicture();
      final dir = await getTemporaryDirectory();
      final out = p.join(
        dir.path,
        'idcard_${DateTime.now().microsecondsSinceEpoch}_$_step.jpg',
      );
      final path = await compute(
        cropCardToFrame,
        CardCropRequest(
          inputPath: shot.path,
          outputPath: out,
          viewW: view.width,
          viewH: view.height,
        ),
      );
      try {
        File(shot.path).deleteSync();
      } catch (_) {}
      _shots.add(path);
      HapticFeedback.mediumImpact();
      if (_shots.length == widget.sides.length) {
        if (mounted) Navigator.of(context).pop(_shots);
        return;
      }
      // Tự chuyển sang mặt kế tiếp.
      if (mounted) setState(() => _step = _shots.length);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chụp không thành công, hãy thử lại')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sideLabel(CardSide s) =>
      s == CardSide.front ? 'MẶT TRƯỚC' : 'MẶT SAU';

  @override
  Widget build(BuildContext context) {
    final side = widget.sides[_step];
    return Scaffold(
      backgroundColor: Colors.black,
      body: _error != null
          ? _ErrorView(message: _error!)
          : (_camera == null || !_camera!.value.isInitialized)
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, box) {
                final view = Size(box.maxWidth, box.maxHeight);
                final frame = cardFrameRect(view.width, view.height);
                final ar = _camera!.value.aspectRatio;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: 1000 * ar,
                        height: 1000,
                        child: CameraPreview(_camera!),
                      ),
                    ),
                    CustomPaint(painter: _FramePainter(frame)),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: frame.top - 72,
                      child: Column(
                        children: [
                          _StepChips(
                            sides: widget.sides,
                            step: _step,
                            label: _sideLabel,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Đặt ${_sideLabel(side).toLowerCase()} thẻ vừa khít khung',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: frame.top + frame.height + 12,
                      child: const Text(
                        'Giữ máy song song với thẻ, đủ sáng, không chói loá',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: IconButton(
                          color: Colors.white,
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: IconButton(
                          color: Colors.white,
                          icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
                          onPressed: _toggleTorch,
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: GestureDetector(
                            onTap: _busy ? null : () => _capture(view),
                            child: Container(
                              width: 72,
                              height: 72,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _busy ? Colors.grey : Colors.white,
                                ),
                                child: _busy
                                    ? const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : null,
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
    );
  }
}

class _StepChips extends StatelessWidget {
  const _StepChips({
    required this.sides,
    required this.step,
    required this.label,
  });

  final List<CardSide> sides;
  final int step;
  final String Function(CardSide) label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < sides.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Chip(
              avatar: i < step
                  ? const Icon(
                      Icons.check_circle,
                      size: 18,
                      color: Colors.green,
                    )
                  : null,
              label: Text('${i + 1}. ${label(sides[i])}'),
              backgroundColor: i == step ? Colors.white : Colors.black54,
              labelStyle: TextStyle(
                color: i == step ? Colors.black : Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
      ],
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.frame);

  final ({double left, double top, double width, double height}) frame;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      frame.left,
      frame.top,
      frame.width,
      frame.height,
    );
    // Bo góc theo thẻ thật (~3.18 mm trên 85.6 mm).
    final radius = Radius.circular(frame.width * 3.18 / 85.6);
    final rrect = RRect.fromRectAndRadius(rect, radius);

    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rrect);
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white70,
    );

    // Dấu góc đậm để dễ căn.
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Colors.lightGreenAccent;
    final l = frame.width * 0.08;
    final r = rect;
    for (final c in [
      [r.topLeft, 1.0, 1.0],
      [r.topRight, -1.0, 1.0],
      [r.bottomLeft, 1.0, -1.0],
      [r.bottomRight, -1.0, -1.0],
    ]) {
      final o = c[0] as Offset;
      final dx = c[1] as double;
      final dy = c[2] as double;
      canvas.drawLine(o, o.translate(dx * l, 0), corner);
      canvas.drawLine(o, o.translate(0, dy * l), corner);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.frame != frame;
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Đóng'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
