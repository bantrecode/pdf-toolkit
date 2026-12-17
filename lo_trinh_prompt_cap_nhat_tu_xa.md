# Lộ Trình & Bộ Prompt Nâng Cấp Cập Nhật Từ Xa (OTA, Remote Config & Server-Driven UI)

Tài liệu này gồm **các bước chuẩn bị + 3 Prompt thực hiện theo thứ tự + 1 bước phát hành/kiểm tra cuối** để ứng dụng Flutter PDF Toolkit có thể:

1. **Đổi giao diện, banner, màu sắc, cờ quảng cáo từ xa (Remote Config)** mà không cần build lại app.
2. **Sắp xếp, ẩn/hiện, gắn nhãn công cụ từ xa (Server-Driven UI)** theo dữ liệu JSON.
3. **Tự kiểm tra, tải và cài bản cập nhật mới ngay trong app (In-App Update)**, kèm chuẩn bị cho **Shorebird Code Push**.

> **Lưu ý khi triển khai với Claude AI:**
>
> - Thực hiện sau khi đã xong các bước làm mới giao diện trong `lo_trinh_prompt_pdf_scanner.md` (Trang chủ / Tài liệu / Công cụ, Dark Studio). Các bước đó đã hoàn tất trong repo.
> - Mở **một phiên chat mới (New Chat)** cho mỗi Prompt để giữ ngữ cảnh sạch.
> - Sau mỗi bước chạy `flutter analyze` và `flutter test`, rồi **commit riêng** từng bước để dễ hoàn tác.
> - Các bước phụ thuộc nhau: Prompt 2 và Prompt 3 dùng lại `RemoteConfigService` của Prompt 1, **không đảo thứ tự**.

---

## Tổng quan kiến trúc

```text
GitHub (repo bantrecode/pdf-toolkit)
 ├─ remote_config.json  ──(raw URL)──►  RemoteConfigService ─► AppTheme / Trang chủ / Lưới công cụ
 └─ Releases (APK + SHA256SUMS) ─────►  UpdateService ─► tải APK ─► kiểm tra SHA-256 ─► trình cài đặt
Shorebird (tuỳ chọn) ─────────────────►  vá code Dart khi mở app (không đổi phiên bản APK)
```

| Việc cần đổi | Công cụ | Người dùng phải làm gì |
|---|---|---|
| Banner, màu, thứ tự/nhãn công cụ, cờ quảng cáo, thông báo | `remote_config.json` | Không (tự cập nhật khi có mạng) |
| Sửa lỗi code Dart / giao diện nhỏ | Shorebird patch | Không (áp dụng ở lần mở app kế tiếp) |
| Plugin native, quyền mới, đổi `AndroidManifest`, đổi asset lớn | GitHub Release (APK mới) | Bấm "Cập nhật ngay" |

---

## Bước 0: Chuẩn bị bắt buộc (làm tay, trước khi chạy Prompt)

Các điểm này quyết định việc cập nhật có chạy được ngoài đời thật hay không. Làm trước để tránh phải sửa lại sau.

1. **Ký APK bằng một khoá cố định (quan trọng nhất).**
   Android chỉ cho phép cài đè khi bản mới được ký **cùng khoá** với bản đang cài. Workflow hiện tại ký bằng khoá debug nếu chưa có secret `ANDROID_KEYSTORE_BASE64`, mỗi lần build khoá debug có thể khác nhau, khi đó người dùng sẽ gặp lỗi "App not installed" lúc tự cập nhật.
   → Tạo keystore và thêm 4 secret (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) theo mục *"Ký APK bằng khoá riêng"* trong `README.md`. **Sao lưu keystore ở nơi an toàn**, mất khoá là không thể cập nhật cho người đang dùng.
   Lưu ý: người đã cài bản ký khác (debug) phải gỡ và cài lại **một lần** khi chuyển sang khoá chính thức.
2. **Chọn nơi đặt file cấu hình.** Mặc định: `remote_config.json` ở thư mục gốc nhánh `main` của repo công khai, URL dạng
   `https://raw.githubusercontent.com/bantrecode/pdf-toolkit/main/remote_config.json`.
   (Raw GitHub có cache CDN khoảng 5 phút, đây là độ trễ bình thường.)
3. **Quy ước phiên bản.** Giữ `version: MAJOR.MINOR.PATCH+BUILD` trong `pubspec.yaml`; tag release dạng `vMAJOR.MINOR.PATCH` (khớp `release.yml`). Số `+BUILD` tăng mỗi lần phát hành.
4. **Quy ước tên file release (đã có sẵn, Prompt 3 phải bám theo):**
   `PdfToolkit-arm64-v8a-release.apk`, `PdfToolkit-armeabi-v7a-release.apk`, `PdfToolkit-x86_64-release.apk`, `SHA256SUMS-android.txt`, `PdfToolkit-windows-x64.zip`, `SHA256SUMS-windows.txt`.
5. **Phạm vi nền tảng.** Cài APK tại chỗ **chỉ áp dụng Android**. Windows/iOS/macOS chỉ hiện thông báo có bản mới và mở trang Releases bằng trình duyệt.
6. **Chính sách cửa hàng.** Nếu sau này đưa app lên Google Play, **tắt** luồng tự tải APK (Play cấm cài APK ngoài cửa hàng) và dùng cập nhật của Play; Remote Config và Shorebird vẫn dùng được. Nên để cờ `app_update.enabled` điều khiển việc này.

**Gói cần thêm vào `pubspec.yaml`** (hiện chưa có, Claude sẽ thêm khi chạy Prompt): `dio`, `cached_network_image`, `package_info_plus`, `crypto` (tính SHA-256). `open_filex`, `path_provider`, `shared_preferences` đã có.

---

## Prompt 1: Cấu Hình Từ Xa & Đổi Giao Diện / Banner Động (Remote Config)

**Mục tiêu:** Đổi banner, tông màu lễ hội, thời hạn mở khóa sau quảng cáo thưởng, bật/tắt quảng cáo từ xa qua `remote_config.json`. Offline-first: mở app là có giao diện ngay từ cache, tải ngầm bản mới khi có mạng.

```text
Hãy xây dựng module "Cấu hình giao diện & tính năng từ xa (Remote Config)" cho ứng dụng Flutter PDF Toolkit này, theo Clean Architecture đã mô tả trong ARCHITECTURE.md (đặt dưới lib/features/remote_config/{data,application}, provider đăng ký trong lib/providers/providers.dart). Cơ chế Offline-First: đọc cache cục bộ để mở app tức thì, đồng thời tải ngầm cấu hình mới khi có mạng, không bao giờ chặn khởi động app.

Yêu cầu chi tiết:

1. Nguồn dữ liệu & cache (`RemoteConfigService`):
   - Tải JSON từ URL cấu hình sẵn trong một hằng số (mặc định https://raw.githubusercontent.com/bantrecode/pdf-toolkit/main/remote_config.json) bằng `dio`, timeout 4 giây. Chỉ chấp nhận HTTPS.
   - Lưu bản tải được vào SharedPreferences (thêm khoá vào `PrefsKeys`), kèm thời điểm tải. Không tải lại nếu lần tải thành công gần nhất cách chưa tới 1 giờ, trừ khi người dùng kéo để làm mới.
   - Thứ tự ưu tiên giá trị: bản tải mới > cache > mặc định trong code (`RemoteConfig.defaults`). Mọi lỗi (mất mạng, timeout, JSON hỏng, sai kiểu) đều bị nuốt an toàn và rơi về lớp ưu tiên kế tiếp, tuyệt đối không crash, không hiện lỗi cho người dùng.
   - Parse có kiểm tra: trường thiếu/sai kiểu thì dùng mặc định cho riêng trường đó, không bỏ cả file. Thêm trường `schema_version` (số nguyên); nếu lớn hơn phiên bản app hiểu được thì bỏ qua phần mới, vẫn dùng phần cũ.
   - Không bao giờ tin dữ liệu từ xa một cách mù quáng: giới hạn `trial_duration_hours` trong khoảng 1–168, màu chỉ nhận từ danh sách preset có sẵn trong app (không nhận mã màu tuỳ ý), URL ảnh phải là HTTPS.

2. Tham số điều khiển từ xa (model `RemoteConfig`, bất biến, có `fromJson`):
   - `theme_preset`: `"default"` (xanh dương), `"tet"` (đỏ vàng), `"christmas"` (xanh lá/đỏ); preset lạ thì dùng `default`. Cho `AppTheme` nhận preset (làm cho cả `light` lẫn `studio`) mà không phá màu hiện tại của Design System.
   - `splash_banner_url`, `home_banner_url`: ảnh banner (dùng `cached_network_image` để cache offline; chuỗi rỗng hoặc lỗi tải thì ẩn hẳn, không để khung trống). Thêm `home_banner_link` (tuỳ chọn) mở bằng trình duyệt ngoài khi chạm.
   - `trial_duration_hours`: thay cho `AppConstants.unlockDuration` (mặc định 24).
   - `enable_ads`: ghi đè `AppConstants.fullAccessTrial` theo quy ước: `enable_ads == false` nghĩa là chế độ dùng thử/mở toàn bộ, không hiện quảng cáo. Nếu chưa có dữ liệu từ xa thì giữ nguyên hằng số hiện tại.
   - `maintenance_message` + `maintenance_blocking` (bool, mặc định false): có nội dung thì hiện thẻ thông báo ở Trang chủ; nếu blocking thì hiện hộp thoại không cho dùng cho tới khi hết bảo trì. Có nút ẩn thẻ không-blocking và nhớ đã ẩn theo nội dung thông báo.
   - Chừa sẵn các khoá `tools` (Prompt 2) và `app_update` (Prompt 3) trong model nhưng chưa xử lý, parse thành `Map`/`List` thô và an toàn nếu thiếu.

3. Tích hợp:
   - Khởi tạo bằng Riverpod: provider đọc cache đồng bộ trước khi `runApp` (không làm chậm khởi động), rồi gọi tải ngầm không `await` ở UI. UI lắng nghe và tự cập nhật khi có cấu hình mới.
   - Nối vào `AppTheme`, màn Trang chủ (banner + thẻ thông báo), màn chờ nếu có, `AdService`/`UnlockManagerService` (cờ quảng cáo và thời hạn mở khóa). Không để service nghiệp vụ phụ thuộc trực tiếp vào widget.
   - Tạo file mẫu `remote_config.json` ở thư mục gốc với đủ trường, có comment giải thích đặt trong `docs/remote_config.md` (JSON không có comment). Ghi rõ từng trường, giá trị hợp lệ, ví dụ cấu hình Tết.

4. Kiểm thử:
   - Unit test: parse đủ trường; thiếu/sai kiểu từng trường; `schema_version` lớn hơn; clamp `trial_duration_hours`; preset lạ; URL không phải HTTPS bị loại.
   - Unit test dịch vụ (dùng Dio giả/`HttpClientAdapter` giả và `SharedPreferences.setMockInitialValues`): tải thành công thì ghi đè cache; lỗi mạng/timeout thì dùng cache; không cache thì dùng mặc định; bản trả về không phải JSON thì giữ cache cũ.
   - Widget test: banner rỗng thì ẩn; thẻ bảo trì hiện/ẩn đúng.
   - `flutter analyze` sạch, toàn bộ test pass. Cập nhật ARCHITECTURE.md (mục mới "Remote Config") và README.md (cách đổi cấu hình từ xa).
```

**Kiểm tra sau khi xong:** tắt mạng, mở app: vẫn hiện đúng giao diện/banner của lần cấu hình trước. Sửa `theme_preset` thành `"tet"`, commit, đợi vài phút, mở lại app (có mạng): màu đổi.

---

## Prompt 2: Giao Diện Công Cụ Động (Server-Driven UI)

**Mục tiêu:** Sắp xếp lại thứ tự công cụ, đổi tên, gắn nhãn `MỚI`/`HOT`/`PRO`, hoặc tạm ẩn công cụ đang bảo trì, hoàn toàn bằng JSON.

```text
Hãy nâng cấp "Công cụ nhanh" ở Trang chủ và lưới công cụ ở tab Công cụ (hiện dựng từ lib/features/home/presentation/tools_catalog.dart) sang mô hình Server-Driven UI, dùng khoá `tools` trong `RemoteConfigService` đã làm ở bước trước:

1. Model dữ liệu (`ToolItemConfig`):
   - `id` (bắt buộc), `title` (tuỳ chọn, thiếu thì dùng tên mặc định trong app), `badge` (`"MỚI"`, `"HOT"`, `"PRO"` hoặc null; giá trị khác thì bỏ qua), `is_visible` (mặc định true), `order` (số nguyên; thiếu thì xếp sau cùng theo thứ tự mặc định).
   - Danh sách `id` hợp lệ lấy từ chính catalog hiện có (ví dụ `scan_doc`, `scan_id`, `merge_pdf`, `split_pdf`, `compress_pdf`, `watermark`, `e_signature`, `ocr`, và mọi công cụ khác đang có trong tools_catalog.dart). Hãy đối chiếu đúng với catalog thực tế, không tự bịa id.

2. Ánh xạ tĩnh, an toàn:
   - Giữ một bảng ánh xạ `id -> (icon lucide, màu pastel, route/hành động)` TRONG APP (không nhận icon/màu/route từ JSON, để tránh dữ liệu từ xa điều hướng sai hoặc trỏ tới thứ không tồn tại). JSON chỉ quyết định: có hiện không, thứ tự, tên, nhãn.
   - Hàm hợp nhất `resolveTools(defaults, remote)`: bỏ qua `id` lạ (không crash), bỏ qua `id` trùng (lấy mục đầu), công cụ không được nhắc tới trong JSON vẫn hiện theo mặc định (thêm công cụ mới vào app không bị mất nếu quên cập nhật JSON), sắp xếp ổn định theo `order`, lọc `is_visible: false`.
   - Nếu `tools` thiếu/rỗng/hỏng thì dùng đúng danh sách mặc định như hiện nay (giao diện không đổi so với trước bước này).
   - Công cụ bị ẩn mà người dùng đang mở sẵn (ví dụ từ "Gần đây") vẫn không gây lỗi.

3. Giao diện:
   - Nhãn badge vẽ ở góc ô công cụ trong `ToolGridItem` (đúng Design System, đọc tốt cả ở chế độ sáng/tối), tên dài không tràn ô.
   - Cả "Công cụ nhanh" (Trang chủ, lấy N mục đầu) và tab Công cụ dùng chung một nguồn dữ liệu, tránh hai danh sách lệch nhau.
   - Cập nhật `remote_config.json` mẫu và docs/remote_config.md với ví dụ khoá `tools`.

4. Kiểm thử:
   - Unit test `resolveTools`: sắp xếp theo `order`; `is_visible: false`; id lạ bị bỏ; id trùng; công cụ không được nhắc tới vẫn hiện; badge lạ bị bỏ; `tools` null/rỗng/sai kiểu thì ra danh sách mặc định.
   - Widget test: badge hiện đúng, công cụ ẩn không xuất hiện, bấm công cụ điều hướng đúng route.
   - `flutter analyze` sạch, toàn bộ test pass. Cập nhật ARCHITECTURE.md.
```

**Kiểm tra sau khi xong:** đổi `order` của `compress_pdf` lên đầu, ẩn `ocr`, gắn `"HOT"` cho `e_signature`, commit rồi mở lại app, bố cục đổi theo.

---

## Prompt 3: Tự Động Cập Nhật Bản Mới & Code Push (Auto-Update)

**Mục tiêu:** App tự phát hiện bản mới, tải đúng file APK cho kiến trúc máy, kiểm tra toàn vẹn rồi mở trình cài đặt; đồng thời sẵn sàng cho Shorebird.

```text
Hãy tích hợp cơ chế cập nhật ứng dụng (Auto-Update) cho app Flutter này, theo Clean Architecture của dự án (lib/features/app_update/{data,application,presentation}):

1. Kiểm tra phiên bản:
   - Dùng `package_info_plus` đọc phiên bản hiện tại (`version` + `buildNumber`).
   - Nguồn phiên bản mới, theo thứ tự ưu tiên: khoá `app_update` trong Remote Config (`latest_version`, `min_supported_version`, `release_notes` dạng danh sách, `apk_urls` theo ABI nếu muốn ghim link, `enabled`), nếu không có thì gọi GitHub Releases API `https://api.github.com/repos/bantrecode/pdf-toolkit/releases/latest` (đọc `tag_name`, `body`, `assets`). Timeout ngắn, lỗi mạng/giới hạn tốc độ của API (HTTP 403/429) thì im lặng bỏ qua, không làm phiền người dùng.
   - Tự kiểm tra khi mở app (tối đa 1 lần / 12 giờ) và có nút "Kiểm tra cập nhật" trong màn Cài đặt/Giới thiệu. Có nút "Để sau" (nhớ phiên bản đã bỏ qua, không nhắc lại phiên bản đó trong 3 ngày). Nếu phiên bản hiện tại < `min_supported_version` thì cập nhật là bắt buộc (không có nút "Để sau").
   - Viết hàm so sánh phiên bản `compareVersions` xử lý đúng dạng `MAJOR.MINOR.PATCH+BUILD`, tiền tố `v`, thiếu phần số (`1.2` = `1.2.0`), so số theo giá trị chứ không theo chuỗi (`1.10.0` > `1.9.0`), và build number chỉ dùng khi ba phần đầu bằng nhau.

2. Tải & cài (chỉ Android):
   - Chọn đúng asset theo ABI của máy (`arm64-v8a`, `armeabi-v7a`, `x86_64`; lấy bằng `device_info_plus` hoặc kênh native `Build.SUPPORTED_ABIS`). Tên asset theo mẫu hiện có của release.yml: `PdfToolkit-<abi>-release.apk`. Không tìm thấy thì mở trang Releases bằng trình duyệt.
   - Hiển thị `AppBottomSheet` gồm số phiên bản mới, `release_notes`, nút **"Cập nhật ngay"**; khi tải thì hiện thanh tiến trình 0% → 100% và nút Huỷ.
   - Dùng `dio` tải vào thư mục cache (`getTemporaryDirectory`), tải ra file `.part` rồi đổi tên sau khi xong; xoá APK cũ còn sót mỗi lần mở app. Xử lý mất mạng giữa chừng (báo lỗi + nút thử lại), hết dung lượng, người dùng huỷ.
   - **Bảo mật bắt buộc:** chỉ tải từ HTTPS và từ danh sách host cho phép (`github.com`, `objects.githubusercontent.com`, `raw.githubusercontent.com`); tải `SHA256SUMS-android.txt` cùng release, tính SHA-256 của APK bằng gói `crypto`, **không khớp thì xoá file và không cài**. Không cài từ URL bất kỳ do Remote Config đưa vào ngoài danh sách host cho phép.
   - Mở trình cài đặt bằng `open_filex` (hoặc kênh native với `FileProvider`). Cấu hình Android: thêm quyền `REQUEST_INSTALL_PACKAGES` vào `AndroidManifest.xml`; thêm `<provider>` FileProvider nếu thư viện đang dùng cần (kiểm tra tài liệu `open_filex` bản đang dùng, đừng thêm thừa); tạo `android/app/src/main/res/xml/file_paths.xml` (hiện chưa có thư mục `res/xml`). Nếu người dùng chưa cấp quyền "Cài ứng dụng không rõ nguồn" thì hướng dẫn vào đúng màn cài đặt rồi quay lại tiếp tục.
   - Nền tảng khác (Windows, iOS, macOS): chỉ hiện thông báo + nút mở trang Releases (`url_launcher` hoặc `open_filex`/`share_plus` tuỳ thứ đã có), không tải về trong app.
   - Tôn trọng cờ `app_update.enabled == false` để tắt hẳn tính năng (dùng khi lên Google Play).

3. Chuẩn bị Shorebird Code Push:
   - Kiểm tra pubspec.yaml, Gradle, `AndroidManifest.xml` (cần quyền INTERNET) để dự án tương thích Shorebird; KHÔNG tự chạy `shorebird init` hay đăng nhập thay tôi, chỉ liệt kê chính xác các lệnh tôi cần tự chạy (`shorebird login`, `shorebird init`, `shorebird release android`, `shorebird patch android`) và file nào sẽ bị thay đổi (`shorebird.yaml`, asset trong pubspec).
   - Nêu rõ giới hạn trong tài liệu: Shorebird chỉ vá code Dart; đổi plugin native, quyền, Manifest, asset lớn hay nâng phiên bản Flutter thì phải phát hành APK mới. Bản patch chỉ áp dụng cho đúng bản `release` đã đăng ký với Shorebird, nên bản đưa lên GitHub phải build bằng `shorebird release android` thì mới vá được.
   - Cân nhắc cập nhật `release.yml` để (tuỳ chọn, bật bằng secret `SHOREBIRD_TOKEN`) build bằng Shorebird; để nguyên đường build hiện tại nếu không có secret.
   - Viết quy trình ngắn gọn "Khi nào dùng patch, khi nào phát hành bản mới" vào README.md và ARCHITECTURE.md.

4. Kiểm thử:
   - Unit test `compareVersions` (`1.2.0+5` > `1.1.9+4`, `1.10.0` > `1.9.0`, `v1.0.0` = `1.0.0`, `1.0.0+3` > `1.0.0+2`, chuỗi rác không crash); chọn asset theo ABI; phân tích phản hồi GitHub Releases (có/không có asset, tag lạ); kiểm tra SHA-256 khớp/không khớp; từ chối host ngoài danh sách; logic "Để sau" và `min_supported_version`.
   - Test dịch vụ tải với Dio giả: tiến trình tăng đúng, lỗi giữa chừng, huỷ.
   - `flutter analyze` sạch, toàn bộ test pass. Không cần test việc mở trình cài đặt thật.
```

**Kiểm tra sau khi xong (bắt buộc trên máy thật):** cài bản `1.1.0` (đã ký bằng khoá chính thức), phát hành `1.1.1` rồi mở app: hiện bottom sheet, tải, cài đè thành công và dữ liệu cũ (tài liệu, cài đặt) vẫn còn.

---

## Bước cuối: Phát hành & kiểm tra tổng thể

Làm sau khi Prompt 3 hoàn tất.

1. Cập nhật `release.yml` để tạo release có ghi chú chuẩn (dùng làm `release_notes`) và vẫn sinh `SHA256SUMS-android.txt`.
2. Quy trình phát hành một bản mới:
   1. Tăng `version` trong `pubspec.yaml` (ví dụ `1.2.0+3`), commit.
   2. `git tag v1.2.0 && git push origin v1.2.0`, chờ GitHub Actions build xong và tạo Release.
   3. (Tuỳ chọn) cập nhật `app_update.latest_version` và `release_notes` trong `remote_config.json` nếu muốn ghim thông tin thay vì lấy từ GitHub API.
   4. Với lỗi Dart nhỏ: dùng `shorebird patch android` thay vì phát hành bản mới.
3. Danh sách kiểm tra cuối:
   - [ ] Tắt mạng: app mở bình thường, giao diện đúng bản cache, không lỗi.
   - [ ] JSON hỏng cố ý (thiếu dấu phẩy): app vẫn chạy bằng cache/mặc định.
   - [ ] `id` công cụ lạ trong JSON: bị bỏ qua, không crash.
   - [ ] Cập nhật cài đè thành công trên máy thật, giữ nguyên dữ liệu.
   - [ ] APK bị sửa (sai checksum): app từ chối cài.
   - [ ] Windows: chỉ hiện thông báo + mở trang Releases.
   - [ ] `flutter analyze` và `flutter test` sạch; ARCHITECTURE.md và README.md đã cập nhật.

---

## Lỗi thường gặp

| Hiện tượng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| "App not installed" khi cập nhật | APK mới ký khác khoá với bản đang cài | Dùng keystore cố định (Bước 0.1); người đã cài bản debug gỡ và cài lại một lần |
| Sửa JSON mà app không đổi | Cache CDN của GitHub Raw (~5 phút) hoặc đang trong khoảng 1 giờ chưa tải lại | Đợi, hoặc kéo để làm mới; kiểm tra JSON hợp lệ |
| Không mở được trình cài đặt | Thiếu `REQUEST_INSTALL_PACKAGES`/`file_paths.xml`, hoặc chưa cấp quyền nguồn không rõ | Kiểm tra Manifest và hướng dẫn người dùng cấp quyền |
| Tải đúng nhưng bị từ chối cài | Sai SHA-256 (tải lỗi hoặc tên asset khác `SHA256SUMS-android.txt`) | Kiểm tra tên file release trong `release.yml` |
| GitHub API trả 403 | Vượt giới hạn 60 yêu cầu/giờ/IP khi chưa đăng nhập | Dùng khoá `app_update` trong Remote Config làm nguồn chính |
| `shorebird patch` không có tác dụng | Bản đang cài không build bằng `shorebird release`, hoặc thay đổi chạm vào native | Phát hành bản mới bằng `shorebird release android` |
