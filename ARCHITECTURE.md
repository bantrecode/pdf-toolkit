# ARCHITECTURE – Ứng dụng PDF Offline (Flutter: Android, iOS, Windows, macOS)

> Trạng thái: đã triển khai: Quét tài liệu (lọc, chỉnh sáng/tương phản, căn 4 góc phối cảnh, bút xoá, watermark, OCR, PDF tìm kiếm được, xuất PDF A4/theo ảnh/JPG), Ghép PDF, Tách trang, Sắp xếp trang, Nén PDF, Công cụ PDF (PDF→ảnh, PDF→văn bản, watermark, số trang), Ghép CCCD vào A4 (camera khung chuẩn + watermark).
> Giai đoạn hiện tại: **dùng thử, mở toàn bộ tính năng** (`AppConstants.fullAccessTrial = true`) – xem mục 7.
> Quy ước: feature-first + tách lớp `presentation / application / data`. State: **Riverpod**.

## 1. Packages đề xuất

| Mục đích | Package | License | Ghi chú |
|---|---|---|---|
| State management | `flutter_riverpod` | MIT | DI + state, dễ test |
| Lưu local | `shared_preferences` | BSD-3 | credits, expiry timestamp, offline grace |
| Quảng cáo | `google_mobile_ads` | Apache-2.0 | Rewarded Ad |
| Kiểm tra mạng | `connectivity_plus` | BSD-3 | Chỉ biết có kết nối mạng, không đảm bảo có internet thật |
| Chọn file/ảnh | `file_picker`, `image_picker` | MIT / BSD | PDF dùng file_picker, ảnh dùng image_picker |
| Đường dẫn/lưu file | `path_provider`, `path` | BSD-3 | Thư mục tạm + app documents |
| Mở/chia sẻ kết quả | `open_filex`, `share_plus` | BSD-3 | |
| Tạo PDF, ảnh → PDF | `pdf` | Apache-2.0 | Tạo PDF mới từ ảnh/trang |
| Render trang PDF | `pdfrx` (PDFium) | MIT | Xem PDF + render trang thành ảnh |
| Xử lý ảnh (nén) | `image` | MIT | Chạy trong Isolate |
| Quét tài liệu | `cunning_document_scanner` | MIT | ML Kit / VisionKit: tự nhận cạnh giấy, nhiều trang (di động) |
| OCR | `google_mlkit_text_recognition` | MIT | Chạy trên máy, chỉ Android/iOS; model Latin (có dấu tiếng Việt, độ chính xác tuỳ ảnh) |
| Camera tuỳ biến | `camera` | BSD-3 | Màn hình chụp thẻ có khung 85.6:53.98 (chỉ di động) |

**Tránh:** `syncfusion_flutter_pdf` (license thương mại, Community License có điều kiện doanh thu).

**Quyết định kỹ thuật (4 nền tảng):**
- Ghép/Tách PDF: `pdfrx` (PDFium) tạo PDF mới từ các trang của file gốc rồi lưu (`core/utils/pdf_page_assembler.dart`). Cùng một code cho cả 4 nền tảng, giữ nguyên chữ chọn được. Không còn code native riêng.
- Nén PDF: render từng trang -> JPEG (`image`, chạy trong isolate) -> dựng lại bằng `pdf`. Trang thành ảnh nên MẤT chữ chọn được.
- Quảng cáo AdMob chỉ có trên Android/iOS. Windows/macOS không có quảng cáo và dùng tự do (`PlatformSupport.supportsAds`).
- Ghép CCCD: di động chụp bằng màn hình camera riêng có khung chuẩn thẻ (`camera`, cắt đúng khung); vẫn chọn từ thư viện + `image_cropper`. Desktop chọn file ảnh và tự cắt giữa theo tỷ lệ thẻ.
- File kết quả lưu trong thư mục riêng của app; Mở/Chia sẻ để lưu ra ngoài (không xin MANAGE_EXTERNAL_STORAGE).
- Build Windows/test cần đường dẫn dự án KHÔNG chứa dấu cách; build iOS/macOS cần máy Mac hoặc CI.

## 2. Cấu trúc `lib/`

```
lib/
├── main.dart                         # Khởi tạo: MobileAds, SharedPreferences, ProviderScope
├── app.dart                          # MaterialApp, theme, router
│
├── core/
│   ├── constants/
│   │   ├── ad_ids.dart               # Test ad unit ID (debug) / ID thật (release)
│   │   └── app_constants.dart        # free_credits=2, thời hạn mở khóa 24h, key prefs
│   ├── errors/
│   │   └── app_exception.dart        # PdfCorruptedException, PdfPasswordException, NoInternetException...
│   ├── utils/
│   │   ├── file_utils.dart           # Tên file đầu ra, dung lượng, thư mục tạm
│   │   └── isolate_runner.dart       # Wrapper compute()/Isolate cho tác vụ nặng
│   └── theme/app_theme.dart
│
├── services/                         # Dùng chung toàn app, không chứa UI
│   ├── unlock_manager_service.dart   # canAccessFeature, consumeFreeCredit, unlockFor24Hours, useOfflineGrace
│   ├── ad_service.dart               # Preload/show Rewarded Ad, callback, check mạng
│   ├── connectivity_service.dart     # Bọc connectivity_plus
│   └── storage_service.dart          # Bọc SharedPreferences (inject được để test)
│
├── features/
│   ├── home/
│   │   └── presentation/home_screen.dart
│   │
│   ├── merge_pdf/
│   │   ├── data/pdf_merge_service.dart          # List<String> paths → đường dẫn file ra
│   │   ├── application/merge_pdf_controller.dart # Riverpod Notifier: danh sách file, reorder, trạng thái
│   │   └── presentation/
│   │       ├── merge_pdf_screen.dart
│   │       └── widgets/                         # file_tile, reorder list
│   │
│   ├── compress_pdf/
│   │   ├── data/pdf_compress_service.dart
│   │   ├── application/compress_pdf_controller.dart
│   │   └── presentation/compress_pdf_screen.dart
│   │
│   ├── image_to_pdf/
│   │   ├── data/image_to_pdf_service.dart
│   │   ├── application/image_to_pdf_controller.dart
│   │   └── presentation/image_to_pdf_screen.dart
│   │
│   ├── pdf_viewer/
│   │   └── presentation/pdf_viewer_screen.dart
│   │
│   └── unlock/                       # UI mở khóa dùng chung cho mọi feature Pro
│       ├── application/unlock_controller.dart   # Điều phối: kiểm quyền → credit/offline grace/xem ad
│       └── presentation/unlock_dialog.dart
│
└── providers/
    └── providers.dart                # Khai báo provider cho các service
```

## 3. Trách nhiệm các file chính

| File | Trách nhiệm | Không được làm |
|---|---|---|
| `unlock_manager_service.dart` | Quyền Pro: credits (mặc định 2), `unlock_expiry_timestamp`, `offline_grace_used`. So sánh `now < expiry` | Không gọi ad, không có UI |
| `ad_service.dart` | Preload Rewarded Ad khi mở app, tải lại sau mỗi lần xem, trả kết quả `earned/failed/unavailable` | Không ghi trạng thái mở khóa (việc của UnlockManager) |
| `unlock_controller.dart` | Luồng: `canAccess` → `consumeFreeCredit` → (không mạng) `useOfflineGrace` → (có mạng) show ad → `unlockFor24Hours` | Không dựng widget |
| `*_service.dart` (PDF) | Thuật toán xử lý file, chạy trong Isolate, ném `AppException` | Không import Flutter UI, không biết đến quảng cáo |
| `*_controller.dart` | State của màn hình, gọi service + UnlockController | Không xử lý file trực tiếp |
| `*_screen.dart` | Chỉ hiển thị và bắt sự kiện | Không chứa logic file/ad |

## 4. Luồng mở khóa (rút gọn)

```
Bấm nút Pro
 └─ canAccessFeature()? (còn hạn 24h)           → chạy
 └─ còn free credit?  → consumeFreeCredit()      → chạy
 └─ khóa:
      ├─ không có mạng & offline_grace chưa dùng → useOfflineGrace() → chạy (1 lần)
      ├─ không có mạng & đã dùng                 → báo cần mạng
      └─ có mạng → Dialog mời xem ad → onUserEarnedReward → unlockFor24Hours() → chạy
```

Lưu ý thiết kế: "1 lượt Cứu nguy Offline mỗi **tháng**" → lưu thêm tháng đã dùng
(`offline_grace_month`, dạng `yyyy-MM`) thay vì cờ bool đơn thuần, để tự reset sang tháng mới.

## 5. Mô hình kiếm tiền (app miễn phí, quảng cáo nhẹ)

- Mọi tính năng đều miễn phí; quảng cáo chỉ để trang trải chi phí duy trì.
- Chính: **Rewarded Ad** (xem video để mở khóa 24h) theo luồng ở mục 4.
- Tùy chọn: 1 **Banner** nhỏ ở màn hình Home, không đặt trong màn hình đang xử lý file.
- Không dùng Interstitial chen ngang lúc đang thao tác, để tránh người dùng gỡ app.

## 6. Quy tắc dự án

- Tên file `snake_case`; service kết thúc `_service.dart`; controller kết thúc `_controller.dart`.
- Tác vụ nặng (ghép, nén, ảnh → PDF) luôn chạy qua `isolate_runner.dart`; giải phóng buffer/ảnh tạm ngay sau khi xử lý từng file.
- Dùng Test Ad ID ở debug; chỉ đổi sang ID thật qua `ad_ids.dart` khi release.
- Hạn chế gian lận: `DateTime.now()` có thể bị chỉnh giờ máy → cân nhắc lưu thêm mốc "lần mở app cuối" để phát hiện đồng hồ lùi (bổ sung ở Bước 2).

## 7. Giai đoạn dùng thử, tính năng mới và bảo mật

### Cờ dùng thử
- `AppConstants.fullAccessTrial = true`: `UnlockController.checkAccess()` luôn trả `unlocked`, `main.dart` không khởi tạo AdMob.
  Đổi sang `false` để quay lại luồng mục 4 (code credit/quảng cáo vẫn còn nguyên, không phải viết lại).
- Mọi controller tính năng vẫn gọi `unlock.acquire(...)` và `commitUsage(...)` nên khi tắt cờ không phải sửa từng màn hình.

### Cấu trúc thêm
```
features/
├── scan_document/data/ocr_service.dart      # ML Kit, chỉ di động; ảnh OCR render ở 2000px xám
├── organize_pdf/                            # Sắp xếp: kéo thả/xoay/xoá, dùng rotatedCW90 của pdfrx => GIỮ chữ
└── pdf_tools/                               # PDF→ảnh, PDF→văn bản, watermark, số trang
    └── data/pdf_tools_service.dart
core/utils/
├── pdf_raster.dart                          # Render trang -> JPEG (dùng chung với Nén PDF)
└── text_image.dart                          # Vẽ chữ Unicode -> PNG (watermark có dấu tiếng Việt)
services/secure_cleanup_service.dart         # Xoá file tạm mỗi lần mở app
```
- Quét: `ScanPage` có thêm `brightness`/`contrast`; bộ lọc thêm `magic`, `lighten`. Điều chỉnh áp dụng sau bộ lọc (`applyAdjustment`).
- Watermark/số trang dựng lại trang từ ảnh nên **mất chữ chọn được** (cùng đánh đổi với Nén PDF); Sắp xếp/Tách/Ghép thì giữ chữ.
- PDF → văn bản chỉ lấy được chữ có sẵn; PDF chụp/quét cần OCR ở màn hình Quét.

### Bảo mật chạy ngầm (không cần người dùng bật)
| Lớp | Biện pháp |
|---|---|
| Dữ liệu | Không tài khoản/analytics/upload; OCR on-device; file kết quả trong thư mục riêng của app |
| File tạm | `SecureCleanupService.wipeTemp()` mỗi lần mở app; `clearWork()` khi rời màn hình quét |
| Android | `allowBackup=false`, `usesCleartextTraffic=false`, ẩn ảnh app ở "gần đây" (`setRecentsScreenshotEnabled` API 33+, `FLAG_SECURE` khi `onPause` với bản thấp hơn) |
| Phân phối | Khoá ký ngoài repo (secrets/`key.properties`, `.gitignore` chặn `*.jks`), checksum SHA-256 mỗi bản |

### Phân phối qua GitHub
`.github/workflows/release.yml`: push tag `v*` -> `analyze` + `test` -> build APK (split ABI) + zip Windows -> đính vào Release.
iOS/macOS chưa có trong CI (cần runner macOS + chứng chỉ Apple).

### Mô-đun quét nâng cao (đã làm)
```
features/scan_document/data/
├── scan_image_processor.dart   # Bộ lọc, sáng/tương phản, dựng PDF (A4 / theo ảnh, lớp chữ OCR vô hình)
├── scan_eraser.dart            # Bút xoá: mặt nạ nét -> ô 128px -> lấp bằng màu giấy lân cận (ảnh tích phân)
├── perspective_warp.dart       # Nắn 4 góc thành chữ nhật (homography Heckbert + song tuyến tính)
├── ocr_service.dart            # ML Kit: văn bản + dòng chữ kèm toạ độ chuẩn hoá
└── document_scan_service.dart  # Điều phối, chạy nặng trong isolate
features/id_card_pdf/data/id_card_frame_cropper.dart  # Khung thẻ -> vùng cắt trong ảnh chụp
core/utils/watermark.dart      # WatermarkOptions + vẽ vào PDF (WatermarkStamp) + đóng lên ảnh (WatermarkRaster)
assets/fonts/NotoSans-Regular.ttf  # Font Unicode (OFL) cho lớp chữ OCR vô hình trong PDF
```
- Bút xoá và căn 4 góc ghi đè ảnh gốc của trang (đặt lại góc xoay về 0); hoàn tác chỉ có trong phiên chỉnh.
- Watermark của màn quét đóng lên pixel khi xuất (PDF và JPG); cỡ chữ tính theo cạnh ngắn ảnh ≙ 595pt (A4). PDF tìm kiếm được cũng mang dấu.
- PDF tìm kiếm được: chữ vô hình co giãn vừa khung dòng của ML Kit, nên bôi đen khớp theo dòng.

### Ký tên điện tử (đã làm)
```
features/signature/
├── data/signature_ink.dart            # Nét vẽ -> mẫu mượt (độ dày theo tốc độ, Chaikin), xuất PNG trong suốt, tự cắt sát viền
├── data/signature_repository.dart     # Thư viện chữ ký (PNG) trong bộ nhớ riêng: lưu nhiều, liệt kê, xoá
└── presentation/
    ├── signature_pad_screen.dart      # CustomPainter: màu mực (đen, xanh bút bi #0033CC, đỏ), độ dày, hoàn tác, xoá
    ├── signature_library_screen.dart  # Chọn / xoá chữ ký đã lưu
    ├── signature_overlay.dart         # Lớp phủ kéo, chụm/xoay 2 ngón, núm đổi cỡ, nút X
    └── signature_place_screen.dart    # Đặt chữ ký lên 1 trang, trả vị trí chuẩn hoá
core/utils/signature_placement.dart   # Toạ độ chuẩn hoá 0..1 <-> pixel, gộp chữ ký lên ảnh (stampSignatures)
```
- Vị trí lưu dạng chuẩn hoá (tâm, bề rộng / bề rộng trang, góc xoay) nên không lệch khi đổi độ phân giải xuất.
- Màn quét: chữ ký gộp lên pixel trong `processScanImage` (sau lọc và watermark) cho PDF, PDF tìm kiếm được và JPG. Xoay, cắt, căn 4 góc sẽ xoá chữ ký đã đặt của trang đó (vì đổi khung); bút xoá thì giữ.
- Công cụ PDF: chọn trang -> đặt chữ ký -> lưu PDF mới. Trang được render lại thành ảnh nên mất chữ chọn được (giống watermark). Góc xoay: màn hình theo chiều kim đồng hồ, PDF ngược lại nên đảo dấu.
- Chữ ký chỉ là hình ảnh, không phải chữ ký số có chứng thư.

### Design System (bước 2 lộ trình UI, chưa áp vào màn hình)
```
core/theme/    app_colors.dart (light, pastel, Dark Studio), app_text_styles.dart, app_theme.dart (AppTheme.light / AppTheme.studio)
core/widgets/  app_primary_button.dart, tool_grid_item.dart, app_bottom_sheet.dart (showAppBottomSheet), empty_state_widget.dart
```
- Icon dùng gói `lucide_icons_flutter`. `AppTheme` chưa gắn vào `MaterialApp`; bước 3-4 sẽ áp dụng (Studio bọc bằng `Theme(data: AppTheme.studio)`).

### Giao diện mới - Trang chủ / Tài liệu / Công cụ (bước 3 lộ trình UI)
```
main.dart                      # MaterialApp dùng AppTheme.light
features/home/
├── data/recent_files_service.dart        # Liệt kê / đổi tên / xoá PDF trong thư mục kết quả
├── application/recent_files_provider.dart
└── presentation/
    ├── home_screen.dart   # Khung NavigationBar 3 tab
    ├── home_tab.dart      # Chào, huy hiệu dùng thử/Pro, 2 hero card, 8 công cụ nhanh, tài liệu gần đây
    ├── files_tab.dart     # Toàn bộ tài liệu đã xuất (+ màn trạng thái trống)
    ├── tools_tab.dart     # Lưới mọi công cụ
    ├── tools_catalog.dart # Danh mục công cụ dùng chung (icon, màu, màn hình đích)
    └── recent_file_tile.dart  # Thẻ file: thumbnail trang 1, menu Xem/Đổi tên/Chia sẻ/Đóng dấu/Xoá (AppBottomSheet)
core/widgets/dashed_file_card.dart  # Thẻ chọn file viền nét đứt (Nén, Tách, Sắp xếp, Công cụ PDF)
```
- `ResultBar` đổi sang thẻ hoàn thành kiểu mới (nút Mở / Chia sẻ). Huy hiệu ở Trang chủ đọc `UnlockManagerService` (hết dùng thử sẽ hiện thời gian Pro còn lại hoặc số lượt miễn phí).
- Logic nghiệp vụ và luồng quảng cáo giữ nguyên. Bước 4 (Dark Studio cho khu vực quét) chưa làm.

### Dark Studio - khu vực quét / chỉnh sửa (bước 4 lộ trình UI)
```
features/scan_document/presentation/
├── scan_document_screen.dart  # Studio: Theme(AppTheme.studio), pill "Trang n / N", PageView vuốt ngang, toolbar icon+chữ, bảng "Xuất file"
├── scan_tool_panels.dart      # FilterPanel (thumbnail thật từng bộ lọc), AdjustPanel (% sáng/tương phản), WatermarkPanel
├── scan_ocr_screen.dart       # Ảnh gốc + văn bản sửa được + Sao chép / Lưu .TXT / PDF tìm kiếm
├── scan_perspective_screen.dart  # Chấm tâm ngắm + kính lúp RawMagnifier khi kéo góc
├── scan_eraser_screen.dart    # Vòng minh hoạ cỡ cọ khi kéo thanh, nút Hoàn tác nổi
└── studio_widgets.dart        # pushStudio, StudioToolButton, PagePill, StudioSlider
```
- Màn hình đẩy bằng `Navigator.push` không thừa kế theme nên phải bọc: dùng `pushStudio` (hoặc `Theme(data: ...)`).
- PageView chỉ cho kéo/pan ảnh khi đã phóng to, để vuốt ngang vẫn đổi được trang.
- Thumbnail bộ lọc tạo bằng `renderPreview(maxSide: 180)` mỗi lần mở bảng (6 ảnh nhỏ, chạy isolate).

### Cấu hình từ xa & cập nhật (lộ trình OTA)
- `features/remote_config`: `RemoteConfigService` tải `remote_config.json` (HTTPS, timeout 4s, ≥1 giờ/lần), cache trong SharedPreferences, rơi về mặc định khi lỗi. `remoteConfigProvider` đọc cache đồng bộ rồi tải ngầm. Điều khiển: `theme_preset`, banner, `trial_duration_hours`, `enable_ads` (ghi đè `fullAccessTrial` qua `fullAccessProvider`), thông báo bảo trì. Chi tiết trường: `docs/remote_config.md`.
- Giao diện công cụ động: `features/home/application/tools_config.dart` (`resolveTools`) hợp nhất danh sách công cụ mặc định với khoá `tools`; icon/màu/route cố định trong `tools_catalog.dart`, JSON chỉ quyết định hiện-ẩn, thứ tự, tên, nhãn. Id lạ bị bỏ qua.
- `features/app_update`: so sánh phiên bản (`app_version.dart`), lấy bản mới từ khoá `app_update` hoặc GitHub Releases API, chọn APK theo ABI, tải bằng Dio, **kiểm tra SHA-256 theo `SHA256SUMS-android.txt`** rồi mở trình cài đặt (`open_filex`, chỉ Android; nền tảng khác mở trang Releases). Chỉ tải từ host GitHub qua HTTPS. Plugin `open_filex` đã có FileProvider riêng nên không cần `file_paths.xml`; Manifest cần `REQUEST_INSTALL_PACKAGES`.
- Khi đưa lên Google Play: đặt `app_update.enabled=false` trong cấu hình từ xa.

### Vá lỗi không cần cài lại (Shorebird, tuỳ chọn)
Dự án tương thích Shorebird (đã có quyền INTERNET). Tôi (người làm repo) tự chạy: `shorebird login`, `shorebird init` (sinh `shorebird.yaml`, thêm vào asset của pubspec), rồi phát hành bản đầu bằng `shorebird release android` thay cho `flutter build apk`. Sửa lỗi Dart sau đó: `shorebird patch android`. Phải phát hành APK mới (tag `v*` trên GitHub) khi đổi plugin native, quyền, Manifest, asset lớn hoặc nâng Flutter. Patch chỉ áp dụng cho đúng bản đã đăng ký bằng `shorebird release`.

### Chưa làm (ứng viên cho bước sau)
Khoá app bằng sinh trắc học, đặt mật khẩu cho PDF (gói `pdf` chưa có cài đặt mã hoá; cần thư viện khác), hoàn tác sau khi đã áp bút xoá/căn góc, tự phát hiện 4 góc trong app (hiện dựa vào máy quét ML Kit), OCR toàn bộ nhiều trang thành 1 file `.txt`,
kiểm thử camera/ML Kit trên máy thật.
