import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/core/theme/app_colors.dart';
import 'package:pdf_toolkit/core/theme/app_theme.dart';
import 'package:pdf_toolkit/features/scan_document/application/scan_document_controller.dart';
import 'package:pdf_toolkit/features/scan_document/presentation/scan_document_screen.dart';
import 'package:pdf_toolkit/features/scan_document/presentation/scan_ocr_screen.dart';
import 'package:pdf_toolkit/features/scan_document/presentation/scan_tool_panels.dart';
import 'package:pdf_toolkit/features/scan_document/presentation/studio_widgets.dart';

Widget studio(Widget child) => MaterialApp(
  theme: AppTheme.studio,
  home: Scaffold(body: child),
);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
  });

  test('theme studio: nền tối #0B0F19', () {
    expect(AppTheme.studio.scaffoldBackgroundColor, AppColors.studioBackground);
    expect(AppTheme.studio.brightness, Brightness.dark);
  });

  testWidgets('PagePill và StudioToolButton', (t) async {
    var tapped = 0;
    await t.pumpWidget(
      studio(
        Column(
          children: [
            const PagePill(current: 1, total: 4),
            StudioToolButton(
              icon: Icons.crop,
              label: 'Chỉnh 4 góc',
              onTap: () => tapped++,
            ),
            const StudioToolButton(icon: Icons.crop, label: 'Tắt', onTap: null),
          ],
        ),
      ),
    );
    expect(find.text('Trang 1 / 4'), findsOneWidget);
    await t.tap(find.text('Chỉnh 4 góc'));
    expect(tapped, 1);
    await t.tap(find.text('Tắt'));
    expect(tapped, 1);
  });

  testWidgets('StudioSlider hiện giá trị phần trăm', (t) async {
    await t.pumpWidget(
      studio(
        StudioSlider(
          label: 'Tương phản',
          valueText: '120%',
          value: 1.2,
          min: 0.5,
          max: 2,
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.text('Tương phản'), findsOneWidget);
    expect(find.text('120%'), findsOneWidget);
  });

  testWidgets('Màn quét trống hiện hướng dẫn bắt đầu', (t) async {
    await t.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ScanDocumentScreen())),
    );
    await t.pump();
    expect(find.text('Quét tài liệu'), findsOneWidget);
  });

  testWidgets('AdjustPanel hiện độ sáng và tương phản mặc định', (t) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.studio,
          home: const Scaffold(body: AdjustPanel()),
        ),
      ),
    );
    expect(find.text('+0%'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('ScanOcrScreen: sao chép đưa văn bản vào clipboard', (t) async {
    String? clip;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clip = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(scanDocumentControllerProvider.notifier);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.studio,
        home: ScanOcrScreen(
          imagePath: null,
          initialText: 'Xin chào Việt Nam',
          controller: controller,
          onSearchablePdf: () async {},
        ),
      ),
    );
    expect(find.text('Xin chào Việt Nam'), findsOneWidget);
    await t.tap(find.text('Sao chép'));
    await t.pump();
    expect(clip, 'Xin chào Việt Nam');
    expect(find.text('Lưu .TXT'), findsOneWidget);
    expect(find.text('PDF tìm kiếm'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(seconds: 1));
  });
}
