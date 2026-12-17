import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdf_toolkit/core/theme/app_colors.dart';
import 'package:pdf_toolkit/core/theme/app_theme.dart';
import 'package:pdf_toolkit/core/widgets/app_bottom_sheet.dart';
import 'package:pdf_toolkit/core/widgets/app_primary_button.dart';
import 'package:pdf_toolkit/core/widgets/empty_state_widget.dart';
import 'package:pdf_toolkit/core/widgets/tool_grid_item.dart';

Widget host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  test('theme: màu và bo góc theo thiết kế', () {
    expect(AppTheme.light.scaffoldBackgroundColor, AppColors.background);
    expect(AppTheme.studio.scaffoldBackgroundColor, AppColors.studioBackground);
    expect(AppTheme.light.colorScheme.primary, AppColors.primary);
    expect(AppTheme.light.useMaterial3, isTrue);
  });

  testWidgets('AppPrimaryButton: cao 52, bấm được, loading chặn bấm', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(
      host(AppPrimaryButton(label: 'Xuất file', onPressed: () => taps++)),
    );
    expect(t.getSize(find.byType(AppPrimaryButton)).height, 52);
    await t.tap(find.text('Xuất file'));
    expect(taps, 1);

    await t.pumpWidget(
      host(
        AppPrimaryButton(
          label: 'Xuất file',
          onPressed: () => taps++,
          loading: true,
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(find.byType(AppPrimaryButton));
    expect(taps, 1);
  });

  testWidgets('ToolGridItem: nhãn dài không tràn, tối đa 2 dòng', (t) async {
    await t.pumpWidget(
      host(
        SizedBox(
          width: 80,
          height: 100,
          child: ToolGridItem(
            icon: LucideIcons.stamp,
            label: 'Đóng dấu Watermark chống giả mạo rất dài',
            onTap: () {},
            colors: AppColors.orange,
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    final text = t.widget<Text>(find.byType(Text));
    expect(text.maxLines, 2);
  });

  testWidgets('AppBottomSheet: có thanh nắm kéo và tiêu đề', (t) async {
    await t.pumpWidget(
      host(
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showAppBottomSheet<void>(
              context: ctx,
              title: 'Tuỳ chọn',
              builder: (_) => const Text('Nội dung'),
            ),
            child: const Text('mở'),
          ),
        ),
      ),
    );
    await t.tap(find.text('mở'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('drag-handle')), findsOneWidget);
    expect(find.text('Tuỳ chọn'), findsOneWidget);
    expect(find.text('Nội dung'), findsOneWidget);
  });

  testWidgets('EmptyStateWidget: hiện nút hành động khi có', (t) async {
    var done = false;
    await t.pumpWidget(
      host(
        EmptyStateWidget(
          icon: LucideIcons.fileText,
          title: 'Chưa có tài liệu',
          message: 'Quét hoặc nhập file để bắt đầu',
          actionLabel: 'Quét ngay',
          onAction: () => done = true,
        ),
      ),
    );
    expect(find.text('Chưa có tài liệu'), findsOneWidget);
    await t.tap(find.text('Quét ngay'));
    expect(done, isTrue);
  });
}
