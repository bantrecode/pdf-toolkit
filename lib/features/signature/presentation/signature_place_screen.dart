import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/signature_placement.dart';
import '../data/signature_repository.dart';
import 'signature_library_screen.dart';
import 'signature_overlay.dart';

/// Đặt chữ ký lên 1 trang ([imagePath]). Trả về danh sách vị trí chuẩn hoá,
/// hoặc `null` nếu người dùng thoát không lưu.
class SignaturePlaceScreen extends ConsumerStatefulWidget {
  const SignaturePlaceScreen({
    super.key,
    required this.imagePath,
    this.initial = const [],
    this.title = 'Đặt chữ ký',
  });

  final String imagePath;
  final List<SignaturePlacement> initial;
  final String title;

  @override
  ConsumerState<SignaturePlaceScreen> createState() =>
      _SignaturePlaceScreenState();
}

class _SignaturePlaceScreenState extends ConsumerState<SignaturePlaceScreen> {
  late List<SignaturePlacement> _items = [...widget.initial];
  double? _pageAspect; // rộng / cao của trang
  int _selected = -1;

  @override
  void initState() {
    super.initState();
    _loadAspect();
    if (_items.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _add());
    } else {
      _selected = _items.length - 1;
    }
  }

  Future<void> _loadAspect() async {
    final bytes = await File(widget.imagePath).readAsBytes();
    final image = await decodeImageFromList(bytes);
    if (mounted) setState(() => _pageAspect = image.width / image.height);
  }

  Future<void> _add() async {
    final theme = Theme.of(context);
    final picked = await Navigator.of(context).push<SavedSignature>(
      MaterialPageRoute(
        builder: (_) =>
            Theme(data: theme, child: const SignatureLibraryScreen()),
      ),
    );
    if (picked == null || !mounted) return;
    final png = await File(picked.path).readAsBytes();
    setState(() {
      _items = [
        ..._items,
        SignaturePlacement(
          path: picked.path,
          aspect: signatureAspect(png),
          cx: 0.5,
          cy: 0.75,
          width: 0.34,
        ),
      ];
      _selected = _items.length - 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _pageAspect;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Thêm chữ ký',
            icon: const Icon(Icons.add),
            onPressed: _add,
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_items),
            child: const Text('Xong'),
          ),
        ],
      ),
      body: aspect == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: AspectRatio(
                  aspectRatio: aspect,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final box = Size(c.maxWidth, c.maxHeight);
                      return GestureDetector(
                        onTap: () => setState(() => _selected = -1),
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Positioned.fill(
                              child: Image.file(
                                File(widget.imagePath),
                                fit: BoxFit.fill,
                              ),
                            ),
                            for (var i = 0; i < _items.length; i++)
                              SignatureOverlay(
                                key: ObjectKey(_items[i].path + i.toString()),
                                placement: _items[i],
                                boxSize: box,
                                selected: i == _selected,
                                onTap: () => setState(() => _selected = i),
                                onChanged: (p) => setState(() => _items[i] = p),
                                onDelete: () => setState(() {
                                  _items = [..._items]..removeAt(i);
                                  _selected = -1;
                                }),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
    );
  }
}
