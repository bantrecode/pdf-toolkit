# PDF Toolkit

Ứng dụng PDF **offline** (Flutter: Android, Windows; iOS/macOS build qua Mac).
Mọi xử lý diễn ra trên máy, không gửi tài liệu lên mạng.

## Tính năng (bản dùng thử – mở toàn bộ)

| Nhóm | Tính năng |
|---|---|
| Quét tài liệu | Quét bằng camera (tự nhận cạnh giấy, nhiều trang), nhập ảnh có sẵn, cắt chữ nhật, **căn 4 góc thủ công (nắn phối cảnh)**, xoay, 6 bộ lọc (Gốc, Màu rõ nét, Màu sống động, Làm sáng, Xám, Đen trắng), chỉnh sáng/tương phản, **bút xoá chữ viết tay/vết bẩn (lấp bằng màu giấy)**, **đóng dấu chống giả mạo**, sắp xếp trang, xuất PDF (khổ **A4** hoặc **theo ảnh**) hoặc ảnh JPG |
| Ký tên | Vẽ chữ ký bằng tay (nét thanh/đậm theo tốc độ, mực đen/xanh bút bi/đỏ, hoàn tác), lưu thư viện nhiều chữ ký (PNG trong suốt, tự cắt viền); đặt lên trang bằng kéo, chụm/xoay; gộp lên ảnh khi xuất PDF/JPG ở màn quét, hoặc ký bất kỳ trang nào của PDF có sẵn ở Công cụ PDF |
| OCR | Trích văn bản trên máy (Android/iOS, ML Kit, tiếng Việt + Anh): sửa nhanh, sao chép, lưu `.txt`, xuất **PDF tìm kiếm được** (ảnh + lớp chữ vô hình, bôi đen/tìm/sao chép được) |
| Giấy tờ | Ghép 2 mặt CCCD/thẻ vào giữa 1 trang A4 đúng kích thước thật (85,6 x 54 mm). Di động: **camera có khung chuẩn tỷ lệ thẻ**, chụp mặt trước rồi tự chuyển mặt sau, tự cắt theo khung; có **watermark** (chữ, màu, độ mờ, cỡ, góc xoay, lặp/ở góc) |
| PDF | Ghép, tách, nén, sắp xếp trang (kéo thả/xoay/xoá), PDF → ảnh, PDF → văn bản, watermark, đánh số trang |

## Tải về (bản mới nhất)

| Nền tảng | Tải trực tiếp |
|---|---|
| Android (hầu hết điện thoại, arm64) | [PdfToolkit-arm64-v8a-release.apk](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/PdfToolkit-arm64-v8a-release.apk) |
| Android đời cũ (32-bit) | [PdfToolkit-armeabi-v7a-release.apk](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/PdfToolkit-armeabi-v7a-release.apk) |
| Android x86_64 (máy ảo) | [PdfToolkit-x86_64-release.apk](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/PdfToolkit-x86_64-release.apk) |
| Windows 64-bit | [PdfToolkit-windows-x64.zip](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/PdfToolkit-windows-x64.zip) |

Các liên kết trên luôn trỏ tới bản phát hành mới nhất; xem mọi bản và ghi chú tại [trang Releases](https://github.com/bantrecode/pdf-toolkit/releases/latest).

1. **Android**: mở file APK, cho phép "Cài đặt ứng dụng không rõ nguồn" cho trình duyệt/Files khi được hỏi.
2. **Windows**: giải nén zip, chạy `pdf_toolkit.exe`.
3. (Tuỳ chọn) Kiểm tra toàn vẹn: so `sha256sum` của file tải về với [SHA256SUMS-android.txt](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/SHA256SUMS-android.txt) / [SHA256SUMS-windows.txt](https://github.com/bantrecode/pdf-toolkit/releases/latest/download/SHA256SUMS-windows.txt).

## Cập nhật & cấu hình từ xa

- **Tự cập nhật (Android):** app tự kiểm tra bản mới (12 giờ/lần, hoặc bấm nút làm mới ở Trang chủ), tải APK đúng kiến trúc máy, kiểm tra SHA-256 rồi mở trình cài đặt. Cần ký các bản phát hành bằng **cùng một khoá** (xem mục ký APK) thì mới cài đè được.
- **Đổi giao diện/công cụ không cần build lại:** sửa `remote_config.json` ở thư mục gốc rồi commit; hướng dẫn trường ở [docs/remote_config.md](docs/remote_config.md).
- **Sửa lỗi nhanh (tuỳ chọn):** dùng Shorebird, xem `ARCHITECTURE.md` mục "Vá lỗi không cần cài lại". Lỗi code Dart: `shorebird patch android`; đổi plugin/quyền hoặc muốn phát hành đầy đủ: tăng version trong `pubspec.yaml`, đẩy tag `vX.Y.Z`.

## Bảo mật (chạy ngầm, không cần bật)

- Không có tài khoản, không analytics, không tải tài liệu lên mạng; OCR chạy hoàn toàn trên máy.
- File kết quả nằm trong thư mục riêng của app; muốn lưu ra ngoài thì dùng Chia sẻ/Mở.
- Mỗi lần mở app tự xoá file tạm còn sót (ảnh quét dở, bản sao PDF đã chọn).
- Android: tắt sao lưu (`allowBackup=false`), chặn HTTP không mã hoá, ẩn nội dung ở màn hình "ứng dụng gần đây".
- Khoá ký không nằm trong repo (xem bên dưới); mỗi bản phát hành có checksum SHA-256.

## Phát hành bản mới (cho người làm repo)

```bash
git tag v1.1.0 && git push origin v1.1.0
```
GitHub Actions (`.github/workflows/release.yml`) sẽ chạy `analyze` + `test`, build APK & zip Windows và đính vào Release.

### Ký APK bằng khoá riêng (nên làm trước khi phát hành rộng)
Không có khoá riêng, APK được ký tạm bằng khoá debug: cài được nhưng **người dùng không cập nhật đè được
nếu sau này bạn đổi khoá**. Tạo khoá một lần và **giữ bản sao an toàn** (mất khoá = không thể cập nhật app):

```bash
keytool -genkey -v -keystore release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias pdftoolkit
base64 -w0 release.jks   # dán vào secret ANDROID_KEYSTORE_BASE64
```
Thêm 4 secret trong *Settings → Secrets and variables → Actions*:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
Build trên máy: tạo `android/key.properties` (đã được `.gitignore`) với `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.

## Chế độ dùng thử / giới hạn tính năng sau này

`AppConstants.fullAccessTrial` (`lib/core/constants/app_constants.dart`) đang là `true`: mở hết tính năng, không quảng cáo.
Đặt `false` để bật lại luồng lượt miễn phí + quảng cáo thưởng đã có sẵn (xem `ARCHITECTURE.md` mục 4).

## Phát triển

```bash
flutter pub get
flutter analyze && flutter test
flutter run
```
Build Windows cần đường dẫn dự án **không chứa dấu cách**.
