/// Phiên bản dạng `MAJOR.MINOR.PATCH+BUILD` (chấp nhận tiền tố `v`, thiếu phần).
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.parts, this.build);

  final List<int> parts; // luôn đủ 3 phần
  final int build;

  /// `null` nếu chuỗi không phải phiên bản hợp lệ.
  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    if (s.isEmpty) return null;
    final plus = s.split('+');
    if (plus.length > 2) return null;
    final nums = plus[0].split('.');
    if (nums.isEmpty || nums.length > 3) return null;
    final parts = <int>[];
    for (final n in nums) {
      final v = int.tryParse(n);
      if (v == null || v < 0) return null;
      parts.add(v);
    }
    while (parts.length < 3) {
      parts.add(0);
    }
    var build = 0;
    if (plus.length == 2) {
      final b = int.tryParse(plus[1]);
      if (b == null || b < 0) return null;
      build = b;
    }
    return AppVersion(parts, build);
  }

  /// Cho `compareVersions`: chuỗi rác coi như 0.0.0.
  @override
  int compareTo(AppVersion other) {
    for (var i = 0; i < 3; i++) {
      final c = parts[i].compareTo(other.parts[i]);
      if (c != 0) return c;
    }
    return build.compareTo(other.build);
  }

  /// Chỉ so 3 phần đầu (bỏ build).
  int compareCore(AppVersion other) {
    for (var i = 0; i < 3; i++) {
      final c = parts[i].compareTo(other.parts[i]);
      if (c != 0) return c;
    }
    return 0;
  }

  @override
  String toString() => '${parts.join('.')}+$build';
}

/// So sánh hai chuỗi phiên bản. Chuỗi không hợp lệ được coi là `0.0.0+0`.
int compareVersions(String a, String b) {
  const zero = AppVersion([0, 0, 0], 0);
  return (AppVersion.tryParse(a) ?? zero).compareTo(
    AppVersion.tryParse(b) ?? zero,
  );
}
