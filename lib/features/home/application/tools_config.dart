import '../presentation/tools_catalog.dart';

/// Cấu hình một ô công cụ nhận từ xa (Server-Driven UI).
/// Icon / màu / route nằm cố định trong app; JSON chỉ quyết định hiện-ẩn,
/// thứ tự, tên và nhãn.
class ToolItemConfig {
  const ToolItemConfig({
    required this.id,
    this.title,
    this.badge,
    this.isVisible = true,
    this.order,
  });

  static const Set<String> allowedBadges = {'MỚI', 'HOT', 'PRO'};

  final String id;
  final String? title;
  final String? badge;
  final bool isVisible;
  final int? order;

  /// `null` nếu không có `id` hợp lệ.
  static ToolItemConfig? tryParse(Map<String, dynamic> m) {
    final id = m['id'];
    if (id is! String || id.isEmpty) return null;
    final title = m['title'];
    final badge = m['badge'];
    final order = m['order'];
    return ToolItemConfig(
      id: id,
      title: title is String && title.trim().isNotEmpty ? title.trim() : null,
      badge: badge is String && allowedBadges.contains(badge.toUpperCase())
          ? badge.toUpperCase()
          : null,
      isVisible: m['is_visible'] != false,
      order: order is num ? order.toInt() : null,
    );
  }
}

/// Hợp nhất danh sách mặc định với cấu hình từ xa.
///
/// - id lạ / trùng bị bỏ qua; công cụ không được nhắc tới vẫn hiện theo mặc định;
/// - `is_visible:false` thì ẩn; sắp xếp ổn định theo `order`.
List<ToolEntry> resolveTools(
  List<ToolEntry> defaults,
  List<Map<String, dynamic>> remote,
) {
  if (remote.isEmpty) return defaults;
  final byId = {for (final t in defaults) t.id: t};
  final cfg = <String, ToolItemConfig>{};
  for (final m in remote) {
    final c = ToolItemConfig.tryParse(m);
    if (c != null && byId.containsKey(c.id)) cfg.putIfAbsent(c.id, () => c);
  }
  final items = <(int, ToolEntry)>[];
  for (var i = 0; i < defaults.length; i++) {
    final d = defaults[i];
    final c = cfg[d.id];
    if (c == null) {
      items.add((i, d));
      continue;
    }
    if (!c.isVisible) continue;
    items.add((c.order ?? i, d.copyWith(label: c.title, badge: c.badge)));
  }
  // sort ổn định: cùng order thì giữ thứ tự mặc định (Dart sort không ổn định).
  final indexed = [for (var i = 0; i < items.length; i++) (items[i], i)];
  indexed.sort((a, b) {
    final c = a.$1.$1.compareTo(b.$1.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  return [for (final e in indexed) e.$1.$2];
}

/// Công cụ nhanh ở Trang chủ (cùng nguồn cấu hình với tab Công cụ).
List<ToolEntry> resolveQuickTools(List<Map<String, dynamic>> remote) =>
    resolveTools(quickTools, remote);
