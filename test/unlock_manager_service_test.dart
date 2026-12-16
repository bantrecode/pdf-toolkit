import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_toolkit/services/storage_service.dart';
import 'package:pdf_toolkit/services/unlock_manager_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;
  late UnlockManagerService svc;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 1, 15, 10);
    svc = UnlockManagerService(await StorageService.create(), clock: () => now);
  });

  test('người dùng mới có 2 lượt, hết thì consume trả false', () async {
    expect(svc.freeCredits, 2);
    expect(await svc.consumeFreeCredit(), isTrue);
    expect(await svc.consumeFreeCredit(), isTrue);
    expect(await svc.consumeFreeCredit(), isFalse);
  });

  test('mở khóa 24h: còn hạn rồi hết hạn', () async {
    expect(svc.canAccessFeature(), isFalse);
    await svc.unlockFor24Hours();
    now = now.add(const Duration(hours: 23));
    expect(svc.canAccessFeature(), isTrue);
    now = now.add(const Duration(hours: 2));
    expect(svc.canAccessFeature(), isFalse);
  });

  test('chỉnh đồng hồ lùi không kéo dài thời hạn', () async {
    await svc.unlockFor24Hours();
    now = now.add(const Duration(hours: 25));
    await svc.consumeFreeCredit(); // ghi nhận mốc thời gian đã thấy
    now = now.subtract(const Duration(hours: 20)); // lùi giờ máy
    expect(svc.canAccessFeature(), isFalse);
  });

  test('offline grace: 1 lần/tháng, sang tháng mới được lại', () async {
    expect(await svc.useOfflineGrace(), isTrue);
    expect(await svc.useOfflineGrace(), isFalse);
    now = DateTime(2026, 2, 1);
    expect(await svc.useOfflineGrace(), isTrue);
  });
}
