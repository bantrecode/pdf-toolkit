import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/core/constants/app_constants.dart';
import 'package:pdf_toolkit/core/theme/app_theme.dart';
import 'package:pdf_toolkit/features/home/application/tools_config.dart';
import 'package:pdf_toolkit/features/home/presentation/tools_catalog.dart';
import 'package:pdf_toolkit/features/remote_config/application/remote_config_provider.dart';
import 'package:pdf_toolkit/features/remote_config/data/remote_config.dart';
import 'package:pdf_toolkit/features/remote_config/data/remote_config_service.dart';
import 'package:pdf_toolkit/features/remote_config/presentation/remote_widgets.dart';
import 'package:pdf_toolkit/providers/providers.dart';
import 'package:pdf_toolkit/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dio giả: trả về nội dung/lỗi định sẵn.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body, {this.fail = false});
  String body;
  bool fail;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    if (fail) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
      );
    }
    return ResponseBody.fromString(body, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('RemoteConfig.fromJson', () {
    test('đủ trường', () {
      final c = RemoteConfig.fromJson({
        'schema_version': 1,
        'theme_preset': 'tet',
        'home_banner_url': 'https://x.com/a.png',
        'trial_duration_hours': 48,
        'enable_ads': false,
        'maintenance_message': ' Bảo trì ',
        'maintenance_blocking': true,
        'tools': [
          {'id': 'ocr'},
        ],
        'app_update': {'latest_version': '1.2.0'},
      });
      expect(c.themePreset, ThemePreset.tet);
      expect(c.homeBannerUrl, 'https://x.com/a.png');
      expect(c.trialDurationHours, 48);
      expect(c.enableAds, isFalse);
      expect(c.maintenanceMessage, 'Bảo trì');
      expect(c.maintenanceBlocking, isTrue);
      expect(c.tools.length, 1);
      expect(c.appUpdate['latest_version'], '1.2.0');
    });

    test('sai kiểu/thiếu thì dùng mặc định từng trường', () {
      final c = RemoteConfig.fromJson({
        'theme_preset': 5,
        'trial_duration_hours': 'abc',
        'enable_ads': 'yes',
        'tools': 'x',
        'app_update': 3,
      });
      expect(c.themePreset, ThemePreset.standard);
      expect(c.trialDurationHours, 24);
      expect(c.enableAds, isNull);
      expect(c.tools, isEmpty);
      expect(c.appUpdate, isEmpty);
      expect(RemoteConfig.fromJson('rác').trialDurationHours, 24);
      expect(RemoteConfig.fromJson(null).themePreset, ThemePreset.standard);
    });

    test('giới hạn giờ, preset lạ, URL không HTTPS', () {
      expect(
        RemoteConfig.fromJson({'trial_duration_hours': 9999})
            .trialDurationHours,
        168,
      );
      expect(
        RemoteConfig.fromJson({'trial_duration_hours': 0}).trialDurationHours,
        1,
      );
      expect(
        RemoteConfig.fromJson({'theme_preset': 'neon'}).themePreset,
        ThemePreset.standard,
      );
      final c = RemoteConfig.fromJson({
        'home_banner_url': 'http://x.com/a.png',
        'splash_banner_url': 'javascript:alert(1)',
      });
      expect(c.homeBannerUrl, '');
      expect(c.splashBannerUrl, '');
    });

    test('schema_version lớn hơn vẫn đọc phần hiểu được', () {
      final c = RemoteConfig.fromJson({
        'schema_version': 99,
        'theme_preset': 'christmas',
        'future_field': {'a': 1},
      });
      expect(c.schemaVersion, 99);
      expect(c.themePreset, ThemePreset.christmas);
    });
  });

  group('RemoteConfigService', () {
    late StorageService storage;
    late DateTime now;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await StorageService.create();
      now = DateTime(2026, 1, 1, 10);
    });

    RemoteConfigService build(_FakeAdapter a) => RemoteConfigService(
      storage,
      dio: Dio()..httpClientAdapter = a,
      clock: () => now,
    );

    test('không có cache và lỗi mạng: dùng mặc định', () async {
      final s = build(_FakeAdapter('', fail: true));
      expect(await s.refresh(), isNull);
      expect(s.loadCached().themePreset, ThemePreset.standard);
    });

    test('tải thành công ghi đè cache', () async {
      final s = build(_FakeAdapter(jsonEncode({'theme_preset': 'tet'})));
      final c = await s.refresh();
      expect(c?.themePreset, ThemePreset.tet);
      expect(s.loadCached().themePreset, ThemePreset.tet);
    });

    test('lỗi mạng sau đó: giữ cache', () async {
      final a = _FakeAdapter(jsonEncode({'theme_preset': 'tet'}));
      final s = build(a);
      await s.refresh();
      a.fail = true;
      expect(await s.refresh(force: true), isNull);
      expect(s.loadCached().themePreset, ThemePreset.tet);
    });

    test('phản hồi không phải JSON object: giữ cache cũ', () async {
      final a = _FakeAdapter(jsonEncode({'theme_preset': 'tet'}));
      final s = build(a);
      await s.refresh();
      a.body = '<html>404</html>';
      expect(await s.refresh(force: true), isNull);
      expect(s.loadCached().themePreset, ThemePreset.tet);
    });

    test('không tải lại trong vòng 1 giờ trừ khi force', () async {
      final a = _FakeAdapter('{}');
      final s = build(a);
      await s.refresh();
      now = now.add(const Duration(minutes: 30));
      await s.refresh();
      expect(a.calls, 1);
      await s.refresh(force: true);
      expect(a.calls, 2);
      now = now.add(const Duration(hours: 2));
      await s.refresh();
      expect(a.calls, 3);
    });

    test('cache hỏng thì dùng mặc định', () async {
      await storage.setString(PrefsKeys.remoteConfigJson, '{hỏng');
      expect(build(_FakeAdapter('')).loadCached().trialDurationHours, 24);
    });
  });

  group('resolveTools', () {
    List<String> ids(List<ToolEntry> l) => [for (final t in l) t.id];

    test('rỗng thì giữ mặc định', () {
      expect(ids(resolveTools(allTools, [])), ids(allTools));
    });

    test('sắp xếp theo order, đổi tên, gắn nhãn', () {
      final r = resolveTools(allTools, [
        {'id': 'ocr', 'order': -1, 'title': 'Đọc chữ', 'badge': 'hot'},
      ]);
      expect(r.first.id, 'ocr');
      expect(r.first.label, 'Đọc chữ');
      expect(r.first.badge, 'HOT');
      expect(r.length, allTools.length);
    });

    test('ẩn công cụ, bỏ id lạ, id trùng, badge lạ', () {
      final r = resolveTools(allTools, [
        {'id': 'ocr', 'is_visible': false},
        {'id': 'khong_ton_tai', 'order': 0},
        {'id': 'merge_pdf', 'badge': 'MỚI'},
        {'id': 'merge_pdf', 'badge': 'HOT'},
        {'id': 'split_pdf', 'badge': 'SIÊU'},
        {'title': 'thiếu id'},
      ]);
      final byId = {for (final t in r) t.id: t};
      expect(byId.containsKey('ocr'), isFalse);
      expect(byId['merge_pdf']!.badge, 'MỚI');
      expect(byId['split_pdf']!.badge, isNull);
      expect(r.length, allTools.length - 1);
    });

    test('công cụ nhanh dùng chung cấu hình', () {
      final r = resolveQuickTools([
        {'id': 'ocr', 'is_visible': false},
      ]);
      expect(r.length, quickTools.length - 1);
    });
  });

  group('providers & UI', () {
    Future<ProviderContainer> container(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      final storage = await StorageService.create();
      final c = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          remoteConfigAutoRefreshProvider.overrideWithValue(false),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test(
      'enable_ads ghi đè fullAccessTrial, giờ mở khóa lấy từ cấu hình',
      () async {
        var c = await container({});
        expect(c.read(fullAccessProvider), AppConstants.fullAccessTrial);
        c = await container({
          PrefsKeys.remoteConfigJson: jsonEncode({
            'enable_ads': true,
            'trial_duration_hours': 6,
          }),
        });
        expect(c.read(fullAccessProvider), isFalse);
        expect(c.read(remoteConfigProvider).unlockDuration.inHours, 6);
      },
    );

    test('preset đổi màu chủ đạo', () {
      expect(
        AppTheme.forPreset(ThemePreset.tet).colorScheme.primary,
        isNot(AppTheme.light.colorScheme.primary),
      );
    });

    testWidgets('banner rỗng thì ẩn; thẻ bảo trì hiện rồi ẩn được', (t) async {
      final c = await container({
        PrefsKeys.remoteConfigJson: jsonEncode({
          'maintenance_message': 'Sắp bảo trì',
        }),
      });
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Scaffold(
              body: Column(children: [HomeBanner(), MaintenanceCard()]),
            ),
          ),
        ),
      );
      expect(find.text('Sắp bảo trì'), findsOneWidget);
      await t.tap(find.byTooltip('Ẩn'));
      await t.pump();
      expect(find.text('Sắp bảo trì'), findsNothing);
    });

    testWidgets('bảo trì chặn hiện phủ màn hình', (t) async {
      final c = await container({
        PrefsKeys.remoteConfigJson: jsonEncode({
          'maintenance_message': 'Đang nâng cấp',
          'maintenance_blocking': true,
        }),
      });
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: MaintenanceGate(child: Scaffold(body: Text('nội dung'))),
          ),
        ),
      );
      expect(find.text('Đang nâng cấp'), findsOneWidget);
    });
  });
}
