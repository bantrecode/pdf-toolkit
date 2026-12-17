import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/core/errors/app_exception.dart';
import 'package:pdf_toolkit/core/theme/app_theme.dart';
import 'package:pdf_toolkit/core/widgets/dashed_file_card.dart';
import 'package:pdf_toolkit/features/home/application/recent_files_provider.dart';
import 'package:pdf_toolkit/features/home/data/recent_files_service.dart';
import 'package:pdf_toolkit/features/home/presentation/files_tab.dart';
import 'package:pdf_toolkit/features/home/presentation/home_screen.dart';
import 'package:pdf_toolkit/features/home/presentation/tools_catalog.dart';
import 'package:pdf_toolkit/features/home/presentation/tools_tab.dart';
import 'package:pdf_toolkit/features/remote_config/application/remote_config_provider.dart';
import 'package:pdf_toolkit/providers/providers.dart';
import 'package:pdf_toolkit/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<List<Override>> _base() async {
  SharedPreferences.setMockInitialValues({});
  return [
    storageServiceProvider.overrideWithValue(await StorageService.create()),
    remoteConfigAutoRefreshProvider.overrideWithValue(false),
  ];
}

void main() {
  homeSmoke();
  group('RecentFilesService', () {
    late Directory dir;
    late RecentFilesService svc;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('recent_');
      svc = RecentFilesService(dir: () async => dir);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    File make(String name, DateTime t) => File('${dir.path}/$name')
      ..writeAsBytesSync([1, 2, 3])
      ..setLastModifiedSync(t);

    test('chỉ liệt kê PDF, mới nhất trước, có giới hạn', () async {
      make('a.pdf', DateTime(2026, 1, 1));
      make('b.PDF', DateTime(2026, 3, 1));
      make('c.jpg', DateTime(2026, 5, 1));
      final all = await svc.list();
      expect(all.map((e) => e.name), ['b.PDF', 'a.pdf']);
      expect((await svc.list(limit: 1)).single.name, 'b.PDF');
    });

    test('đổi tên: giữ .pdf, làm sạch ký tự cấm, chặn trùng/rỗng', () async {
      final a = make('a.pdf', DateTime(2026, 1, 1));
      make('b.pdf', DateTime(2026, 1, 2));
      final renamed = await svc.rename(a.path, 'Hợp đồng: 1/2.pdf');
      expect(renamed.endsWith('Hợp đồng_ 1_2.pdf'), isTrue);
      expect(File(renamed).existsSync(), isTrue);
      expect(() => svc.rename(renamed, '  '), throwsA(isA<AppException>()));
      expect(() => svc.rename(renamed, 'b'), throwsA(isA<AppException>()));
    });

    test('xoá file, xoá lại không lỗi', () async {
      final a = make('a.pdf', DateTime(2026, 1, 1));
      await svc.delete(a.path);
      await svc.delete(a.path);
      expect(await svc.list(), isEmpty);
    });
  });

  testWidgets('DashedFileCard: trạng thái trống và đã chọn', (t) async {
    var taps = 0;
    Widget app(String? name) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DashedFileCard(
          onTap: () => taps++,
          fileName: name,
          fileSize: 2048,
        ),
      ),
    );
    await t.pumpWidget(app(null));
    expect(find.text('Chọn file PDF'), findsOneWidget);
    await t.tap(find.byType(DashedFileCard));
    expect(taps, 1);
    await t.pumpWidget(app('hop_dong.pdf'));
    expect(find.text('hop_dong.pdf'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.text('Đổi'), findsOneWidget);
  });

  test('danh mục: 8 công cụ nhanh, mọi nhãn khác nhau trong tab Công cụ', () {
    expect(quickTools.length, 8);
    final labels = allTools.map((e) => e.label).toList();
    expect(labels.toSet().length, labels.length);
  });

  testWidgets('ToolsTab hiện đủ công cụ, không tràn chữ', (t) async {
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: await _base(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: ToolsTab()),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.text('Gộp PDF'), findsOneWidget);
    expect(find.text('Quét tài liệu'), findsOneWidget);
  });

  testWidgets('FilesTab trống hiện màn trạng thái và nút quét', (t) async {
    var scanned = false;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await _base(),
          recentFilesProvider.overrideWith((ref) async => <RecentFile>[]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: FilesTab(onScan: () => scanned = true)),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Chưa có tài liệu nào'), findsOneWidget);
    await t.tap(find.text('Quét tài liệu'));
    expect(scanned, isTrue);
  });
}

void homeSmoke() {
  testWidgets('HomeScreen: 3 tab, chuyển tab, hero card', (t) async {
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await _base(),
          recentFilesProvider.overrideWith((ref) async => <RecentFile>[]),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Quét CCCD / Thẻ'), findsOneWidget);
    expect(find.text('Dùng thử đầy đủ'), findsOneWidget);
    await t.tap(find.text('Tài liệu').last);
    await t.pumpAndSettle();
    expect(find.text('Chưa có tài liệu nào'), findsOneWidget);
  });
}
