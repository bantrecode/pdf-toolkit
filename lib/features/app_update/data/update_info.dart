import 'app_version.dart';

/// Kết quả kiểm tra cập nhật.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    required this.required,
    this.apkUrl,
    this.checksumUrl,
    required this.pageUrl,
  });

  final String version;
  final List<String> notes;

  /// Phiên bản hiện tại thấp hơn `min_supported_version`.
  final bool required;
  final String? apkUrl;
  final String? checksumUrl;
  final String pageUrl;
}

/// Nguồn thông tin bản mới (chưa so sánh với bản đang chạy).
class LatestRelease {
  const LatestRelease({
    required this.version,
    this.minSupported,
    this.notes = const [],
    this.assets = const {},
  });

  final String version;
  final String? minSupported;
  final List<String> notes;

  /// tên file -> URL tải.
  final Map<String, String> assets;

  /// Từ khoá `app_update` của Remote Config. `null` nếu không có thông tin.
  static LatestRelease? fromConfig(Map<String, dynamic> m) {
    final v = m['latest_version'];
    if (v is! String || AppVersion.tryParse(v) == null) return null;
    final min = m['min_supported_version'];
    final notes = m['release_notes'];
    return LatestRelease(
      version: v,
      minSupported: min is String && AppVersion.tryParse(min) != null
          ? min
          : null,
      notes: notes is List ? [for (final n in notes) n.toString()] : const [],
    );
  }

  /// Từ phản hồi GitHub Releases API.
  static LatestRelease? fromGithub(Object? json) {
    if (json is! Map) return null;
    final tag = json['tag_name'];
    if (tag is! String || AppVersion.tryParse(tag) == null) return null;
    final body = json['body'];
    final assets = <String, String>{};
    final list = json['assets'];
    if (list is List) {
      for (final a in list) {
        if (a is Map &&
            a['name'] is String &&
            a['browser_download_url'] is String) {
          assets[a['name'] as String] = a['browser_download_url'] as String;
        }
      }
    }
    return LatestRelease(
      version: tag,
      notes: body is String
          ? body
                .split('\n')
                .map((l) => l.replaceFirst(RegExp(r'^\s*[-*]\s*'), '').trim())
                .where((l) => l.isNotEmpty && !l.startsWith('#'))
                .take(8)
                .toList()
          : const [],
      assets: assets,
    );
  }
}

/// Chọn tên asset APK theo ABI ưu tiên của máy (`supportedAbis` đã sắp ưu tiên).
String? pickApkName(List<String> abis, Iterable<String> available) {
  const known = {'arm64-v8a', 'armeabi-v7a', 'x86_64'};
  final names = available.toSet();
  for (final abi in abis) {
    if (!known.contains(abi)) continue;
    final n = 'PdfToolkit-$abi-release.apk';
    if (names.isEmpty || names.contains(n)) return n;
  }
  return null;
}

/// Danh sách host được phép tải bản cập nhật.
bool isAllowedDownloadHost(String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'https') return false;
  final h = u.host.toLowerCase();
  return h == 'github.com' ||
      h == 'raw.githubusercontent.com' ||
      h.endsWith('.githubusercontent.com');
}

/// Lấy SHA-256 của [fileName] từ nội dung `SHA256SUMS`.
String? parseChecksum(String content, String fileName) {
  for (final line in content.split('\n')) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) continue;
    final name = parts.last.replaceFirst('*', '');
    if (name == fileName && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(parts[0])) {
      return parts[0].toLowerCase();
    }
  }
  return null;
}

/// So sánh với phiên bản đang chạy. `null` nếu không có bản mới hơn.
UpdateInfo? evaluateUpdate({
  required String current,
  required LatestRelease latest,
  required List<String> abis,
  required String repoUrl,
}) {
  final cur = AppVersion.tryParse(current);
  final lat = AppVersion.tryParse(latest.version);
  if (cur == null || lat == null) return null;
  if (lat.compareTo(cur) <= 0) return null;
  final min = AppVersion.tryParse(latest.minSupported);
  final tag = 'v${lat.parts.join('.')}';
  final apk = pickApkName(abis, latest.assets.keys);
  String urlOf(String name) =>
      latest.assets[name] ?? '$repoUrl/releases/download/$tag/$name';
  return UpdateInfo(
    version: latest.version.replaceFirst(RegExp('^[vV]'), ''),
    notes: latest.notes,
    required: min != null && cur.compareCore(min) < 0,
    apkUrl: apk == null ? null : urlOf(apk),
    checksumUrl: apk == null ? null : urlOf('SHA256SUMS-android.txt'),
    pageUrl: '$repoUrl/releases/tag/$tag',
  );
}
