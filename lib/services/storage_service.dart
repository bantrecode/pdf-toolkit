import 'package:shared_preferences/shared_preferences.dart';

/// Lớp bọc mỏng SharedPreferences để dễ thay thế khi test.
class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static Future<StorageService> create() async =>
      StorageService(await SharedPreferences.getInstance());

  int? getInt(String key) => _prefs.getInt(key);
  String? getString(String key) => _prefs.getString(key);
  bool containsKey(String key) => _prefs.containsKey(key);

  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);
}
