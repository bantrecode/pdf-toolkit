import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/providers.dart';
import '../../../services/ad_service.dart';

/// Mời xem quảng cáo để mở khóa 24h. Trả về `true` nếu mở khóa thành công.
Future<bool> showUnlockDialog(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _UnlockDialog(),
  );
  return ok ?? false;
}

class _UnlockDialog extends ConsumerStatefulWidget {
  const _UnlockDialog();

  @override
  ConsumerState<_UnlockDialog> createState() => _UnlockDialogState();
}

class _UnlockDialogState extends ConsumerState<_UnlockDialog> {
  bool _loading = false;
  String? _message;

  Future<void> _watch() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    final result = await ref.read(unlockControllerProvider).watchAdToUnlock();
    if (!mounted) return;
    if (result == AdShowResult.rewarded) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _loading = false;
      _message = switch (result) {
        AdShowResult.dismissedWithoutReward =>
          'Bạn cần xem hết video để mở khóa.',
        AdShowResult.noInternet => 'Không có kết nối mạng.',
        AdShowResult.notAvailable =>
          'Quảng cáo chưa sẵn sàng, vui lòng thử lại sau vài giây.',
        _ => 'Không hiển thị được quảng cáo, vui lòng thử lại.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mở khóa 24 giờ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Xem một video ngắn để dùng miễn phí mọi tính năng '
            'trong 24 giờ. Quảng cáo giúp ứng dụng duy trì miễn phí.',
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Để sau'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : _watch,
          icon: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.play_circle_outline),
          label: const Text('Xem video'),
        ),
      ],
    );
  }
}
