# PDF Toolkit

Ứng dụng PDF **offline** (Flutter: Android, Windows; iOS/macOS build qua Mac).
Mọi xử lý diễn ra trên máy, không gửi tài liệu lên mạng.

## Tính năng (bản dùng thử – mở toàn bộ)

| Nhóm | Tính năng |
|---|---|
| Quét tài liệu | Quét bằng camera (tự nhận cạnh giấy, nhiều trang), nhập ảnh có sẵn, cắt/xoay, 6 bộ lọc (Gốc, Màu rõ nét, Màu sống động, Làm sáng, Xám, Đen trắng), chỉnh sáng/tương phản, sắp xếp trang, xuất PDF hoặc ảnh JPG |
| OCR | Trích văn bản từ trang quét ngay trên máy (Android/iOS, ML Kit) |
| Giấy tờ | Ghép 2 mặt CCCD vào 1 trang A4 |
| PDF | Ghép, tách, nén, sắp xếp trang (kéo thả/xoay/xoá), PDF → ảnh, PDF → văn bản, watermark, đánh số trang |

## Cài đặt từ GitHub

1. Vào tab **Releases** của repo, chọn bản mới nhất.
2. **Android**: tải `PdfToolkit-arm64-v8a-release.apk` (hầu hết điện thoại hiện nay),
   mở file và cho phép "Cài đặt ứng dụng không rõ nguồn" cho trình duyệt/Files khi được hỏi.
3. **Windows**: tải `PdfToolkit-windows-x64.zip`, giải nén, chạy `pdf_toolkit.exe`.
4. (Tuỳ chọn) Kiểm tra toàn vẹn: so `sha256sum` của file tải về với file `SHA256SUMS-*.txt` cùng trang.

## Bảo mật (chạy ngầm, không cần bật)

- Không có tài khoản, không analytics, không tải tài liệu lên mạng; OCR chạy hoàn toàn trên máy.
- File kết quả nằm trong thư mục riêng của app; muốn lưu ra ngoài thì dùng Chia sẻ/Mở.
- Mỗi lần mở app tự xoá file tạm còn sót (ảnh quét dở, bản sao PDF đã chọn).
- Android: tắt sao lưu (`allowBackup=false`), chặn HTTP không mã hoá, ẩn nội dung ở màn hình "ứng dụng gần đây".
- Khoá ký không nằm trong repo (xem bên dưới); mỗi bản phát hành có checksum SHA-256.

## Phát hành bản mới (cho người làm repo)

```bash
git tag v1.0.0 && git push origin v1.0.0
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
