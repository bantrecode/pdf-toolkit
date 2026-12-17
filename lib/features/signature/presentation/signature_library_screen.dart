import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../data/signature_repository.dart';
import 'signature_pad_screen.dart';

/// Thư viện chữ ký đã lưu. Chạm 1 chữ ký để chọn (trả về [SavedSignature]).
class SignatureLibraryScreen extends ConsumerStatefulWidget {
  const SignatureLibraryScreen({super.key});

  @override
  ConsumerState<SignatureLibraryScreen> createState() =>
      _SignatureLibraryScreenState();
}

class _SignatureLibraryScreenState
    extends ConsumerState<SignatureLibraryScreen> {
  List<SavedSignature>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ref.read(signatureRepositoryProvider).list();
    if (mounted) setState(() => _items = list);
  }

  Future<void> _create() async {
    final theme = Theme.of(context);
    final saved = await Navigator.of(context).push<SavedSignature>(
      MaterialPageRoute(
        builder: (_) => Theme(data: theme, child: const SignaturePadScreen()),
      ),
    );
    if (saved == null || !mounted) return;
    // Vừa vẽ xong thì dùng luôn.
    Navigator.of(context).pop(saved);
  }

  Future<void> _delete(SavedSignature s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá chữ ký này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(signatureRepositoryProvider).delete(s.path);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('Chữ ký của tôi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.draw),
        label: const Text('Vẽ chữ ký mới'),
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Chưa có chữ ký nào. Chạm "Vẽ chữ ký mới" để tạo, '
                  'chữ ký được lưu trên máy để dùng lại.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.7,
              children: [
                for (final s in items)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(s),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Image.file(
                                File(s.path),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: IconButton(
                              tooltip: 'Xoá chữ ký',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _delete(s),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
