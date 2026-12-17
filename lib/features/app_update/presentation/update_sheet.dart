import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/app_bottom_sheet.dart';
import '../application/app_update_provider.dart';
import '../data/update_info.dart';
import '../data/update_service.dart';

/// Kiểm tra và hiện hộp thoại cập nhật (nếu có). [manual] hiện thông báo
/// "đã là bản mới nhất" khi không có gì.
Future<void> runUpdateCheck(
  BuildContext context,
  WidgetRef ref, {
  bool manual = false,
}) async {
  final info = await checkForUpdate(ref, manual: manual);
  if (!context.mounted) return;
  if (info == null) {
    if (manual) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bạn đang dùng phiên bản mới nhất (hoặc chưa có mạng).',
          ),
        ),
      );
    }
    return;
  }
  await showAppBottomSheet<void>(
    context: context,
    title: 'Có phiên bản mới ${info.version}',
    builder: (_) => UpdateSheetBody(info: info),
  );
}

class UpdateSheetBody extends ConsumerStatefulWidget {
  const UpdateSheetBody({super.key, required this.info});
  final UpdateInfo info;

  @override
  ConsumerState<UpdateSheetBody> createState() => _UpdateSheetBodyState();
}

class _UpdateSheetBodyState extends ConsumerState<UpdateSheetBody> {
  double? _progress; // null = chưa tải
  String? _error;
  CancelToken? _cancel;

  bool get _canInstallInApp => Platform.isAndroid && widget.info.apkUrl != null;

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  Future<void> _openPage() => launchUrl(
    Uri.parse(widget.info.pageUrl),
    mode: LaunchMode.externalApplication,
  );

  Future<void> _start() async {
    final service = ref.read(updateServiceProvider);
    final token = _cancel = CancelToken();
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      final file = await service.downloadAndVerify(
        widget.info,
        cancelToken: token,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() => _progress = 1);
      await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );
    } on UpdateException catch (e) {
      if (mounted) {
        setState(() {
          _progress = null;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final downloading = _progress != null && _progress! < 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (info.required)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Phiên bản hiện tại không còn được hỗ trợ.'),
            ),
          if (info.notes.isNotEmpty) ...[
            Text('Có gì mới', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            for (final n in info.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $n'),
              ),
            const SizedBox(height: 8),
          ],
          if (_progress != null) ...[
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 6),
            Text('Đang tải ${(_progress! * 100).round()}%'),
            const SizedBox(height: 8),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (downloading)
            OutlinedButton(
              onPressed: () => _cancel?.cancel(),
              child: const Text('Huỷ'),
            )
          else ...[
            FilledButton(
              onPressed: _canInstallInApp ? _start : _openPage,
              child: Text(
                _canInstallInApp
                    ? (_error != null ? 'Thử lại' : 'Cập nhật ngay')
                    : 'Mở trang tải',
              ),
            ),
            if (!info.required) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  await ref.read(updateServiceProvider).skip(info.version);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Để sau'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
