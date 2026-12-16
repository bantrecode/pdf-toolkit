import 'package:connectivity_plus/connectivity_plus.dart';

/// Kiểm tra thiết bị có kết nối mạng hay không.
///
/// Lưu ý: chỉ cho biết có giao diện mạng (wifi/4G...), không đảm bảo
/// internet thật sự thông. Việc tải quảng cáo thất bại vẫn được xử lý riêng.
class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Future<bool> hasConnection() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}
