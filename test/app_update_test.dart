import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/core/constants/app_constants.dart';
import 'package:pdf_toolkit/features/app_update/data/app_version.dart';
import 'package:pdf_toolkit/features/app_update/data/update_info.dart';
import 'package:pdf_toolkit/features/app_update/data/update_service.dart';
import 'package:pdf_toolkit/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.routes);
  final Map<String, Object> routes; // url -> String | List<int> | Exception
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? s,
    Future<void>? c,
  ) async {
    final r = routes[o.uri.toString()];
    if (r == null) return ResponseBody.fromString('not found', 404);
    if (r is Exception) throw r;
    if (r is String) {
      return ResponseBody.fromString(
        r,
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final bytes = r as List<int>;
    return ResponseBody.fromBytes(
      bytes,
      200,
      headers: {
        Headers.contentLengthHeader: ['${bytes.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('compareVersions', () {
    test('thứ tự', () {
      expect(compareVersions('1.2.0+5', '1.1.9+4'), greaterThan(0));
      expect(compareVersions('1.10.0', '1.9.0'), greaterThan(0));
      expect(compareVersions('v1.0.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0+3', '1.0.0+2'), greaterThan(0));
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('1.0.0', '1.0.1'), lessThan(0));
    });
    test('chuỗi rác không crash', () {
      expect(compareVersions('abc', '1.0.0'), lessThan(0));
      expect(AppVersion.tryParse('1.x.0'), isNull);
      expect(AppVersion.tryParse('1.2.3.4'), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse(null), isNull);
    });
  });

  group('evaluateUpdate', () {
    const repo = UpdateService.repoUrl;
    test('chọn APK theo ABI và dựng URL từ tag', () {
      final i = evaluateUpdate(
        current: '1.1.0+2',
        latest: const LatestRelease(version: '1.2.0'),
        abis: ['arm64-v8a', 'armeabi-v7a'],
        repoUrl: repo,
      )!;
      expect(i.apkUrl, endsWith('/v1.2.0/PdfToolkit-arm64-v8a-release.apk'));
      expect(i.checksumUrl, endsWith('/SHA256SUMS-android.txt'));
      expect(i.required, isFalse);
    });
    test('không có bản mới hơn', () {
      expect(
        evaluateUpdate(
          current: '1.2.0+3',
          latest: const LatestRelease(version: 'v1.2.0+3'),
          abis: ['arm64-v8a'],
          repoUrl: repo,
        ),
        isNull,
      );
    });
    test('bắt buộc khi thấp hơn min_supported_version', () {
      final i = evaluateUpdate(
        current: '1.0.0',
        latest: const LatestRelease(version: '1.2.0', minSupported: '1.1.0'),
        abis: ['x86_64'],
        repoUrl: repo,
      )!;
      expect(i.required, isTrue);
    });
    test(
      'GitHub API: lấy asset và ghi chú; asset thiếu ABI thì chọn ABI kế',
      () {
        final latest = LatestRelease.fromGithub({
          'tag_name': 'v1.3.0',
          'body': '## Mới\n- Tính năng A\n* Tính năng B',
          'assets': [
            {
              'name': 'PdfToolkit-armeabi-v7a-release.apk',
              'browser_download_url': 'https://github.com/x/a.apk',
            },
          ],
        })!;
        expect(latest.notes, ['Tính năng A', 'Tính năng B']);
        expect(
          pickApkName(['arm64-v8a', 'armeabi-v7a'], latest.assets.keys),
          'PdfToolkit-armeabi-v7a-release.apk',
        );
        expect(pickApkName(['mips'], latest.assets.keys), isNull);
        expect(LatestRelease.fromGithub({'tag_name': 'lạ'}), isNull);
        expect(LatestRelease.fromGithub('x'), isNull);
      },
    );
  });

  test('chỉ cho phép host GitHub qua HTTPS', () {
    expect(isAllowedDownloadHost('https://github.com/a/b.apk'), isTrue);
    expect(
      isAllowedDownloadHost('https://objects.githubusercontent.com/x'),
      isTrue,
    );
    expect(isAllowedDownloadHost('http://github.com/a'), isFalse);
    expect(isAllowedDownloadHost('https://evil.com/a.apk'), isFalse);
    expect(isAllowedDownloadHost('https://github.com.evil.com/a'), isFalse);
  });

  test('parseChecksum', () {
    final h = 'a' * 64;
    expect(
      parseChecksum(
        '$h  PdfToolkit-x86_64-release.apk\n',
        'PdfToolkit-x86_64-release.apk',
      ),
      h,
    );
    expect(parseChecksum('$h  other.apk', 'x.apk'), isNull);
    expect(parseChecksum('zz  x.apk', 'x.apk'), isNull);
  });

  group('UpdateService', () {
    late Directory tmp;
    late StorageService storage;
    late DateTime now;
    final bytes = utf8.encode('apk-bytes' * 100);
    final goodSum = sha256.convert(bytes).toString();
    const name = 'PdfToolkit-arm64-v8a-release.apk';
    const apk = 'https://github.com/x/$name';
    const sums = 'https://github.com/x/SHA256SUMS-android.txt';

    UpdateInfo info({String? apkUrl = apk}) => UpdateInfo(
      version: '1.2.0',
      notes: const [],
      required: false,
      apkUrl: apkUrl,
      checksumUrl: sums,
      pageUrl: 'https://github.com/x',
    );

    UpdateService svc(Map<String, Object> routes) => UpdateService(
      storage,
      dio: Dio()..httpClientAdapter = _Adapter(routes),
      clock: () => now,
      tempDir: () async => tmp,
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await StorageService.create();
      now = DateTime(2026, 1, 1, 8);
      tmp = Directory.systemTemp.createTempSync('upd_');
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('tải đúng: tiến trình lên 100% và file được giữ lại', () async {
      final progress = <double>[];
      final f = await svc({apk: bytes, sums: '$goodSum  $name\n'})
          .downloadAndVerify(info(), onProgress: progress.add);
      expect(await f.length(), bytes.length);
      expect(progress.last, 1.0);
    });

    test('sai SHA-256: từ chối và xoá file', () async {
      final s = svc({apk: bytes, sums: '${'0' * 64}  $name\n'});
      await expectLater(
        s.downloadAndVerify(info()),
        throwsA(isA<UpdateException>()),
      );
      final dir = Directory('${tmp.path}/updates');
      expect(dir.listSync(), isEmpty);
    });

    test('host lạ bị từ chối', () async {
      await expectLater(
        svc({}).downloadAndVerify(info(apkUrl: 'https://evil.com/$name')),
        throwsA(isA<UpdateException>()),
      );
    });

    test('lỗi mạng giữa chừng báo lỗi, không để lại .part', () async {
      final s = svc({
        sums: '$goodSum  $name\n',
        apk: DioException(
          requestOptions: RequestOptions(path: apk),
          type: DioExceptionType.connectionError,
        ),
      });
      await expectLater(
        s.downloadAndVerify(info()),
        throwsA(isA<UpdateException>()),
      );
      expect(Directory('${tmp.path}/updates').listSync(), isEmpty);
    });

    test(
      'check: dùng app_update trong cấu hình, tắt được bằng enabled',
      () async {
        final s = svc({});
        final i = await s.check(
          currentVersion: '1.1.0+2',
          configUpdate: {
            'latest_version': '1.2.0',
            'release_notes': ['A'],
          },
          abis: ['arm64-v8a'],
        );
        expect(i?.version, '1.2.0');
        expect(i?.notes, ['A']);
        expect(
          await s.check(
            currentVersion: '1.1.0+2',
            configUpdate: {'enabled': false, 'latest_version': '1.2.0'},
            abis: ['arm64-v8a'],
          ),
          isNull,
        );
      },
    );

    test('check: lỗi mạng GitHub thì im lặng', () async {
      expect(
        await svc(
          {},
        ).check(currentVersion: '1.0.0', configUpdate: {}, abis: ['arm64-v8a']),
        isNull,
      );
    });

    test('giới hạn 12 giờ và "Để sau" 3 ngày', () async {
      final s = svc({});
      expect(s.dueForAutoCheck, isTrue);
      await s.check(currentVersion: '1.0.0', configUpdate: {}, abis: []);
      expect(s.dueForAutoCheck, isFalse);
      now = now.add(const Duration(hours: 13));
      expect(s.dueForAutoCheck, isTrue);
      await s.skip('1.2.0');
      expect(s.isSkipped('1.2.0'), isTrue);
      expect(s.isSkipped('1.3.0'), isFalse);
      now = now.add(const Duration(days: 4));
      expect(s.isSkipped('1.2.0'), isFalse);
      expect(PrefsKeys.updateSkipVersion, isNotEmpty);
    });
  });
}
