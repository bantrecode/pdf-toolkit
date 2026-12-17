# Lộ Trình & Bộ Prompt Hoàn Thiện Ứng Dụng PDF & Document Scanner (Flutter)

Tài liệu này tổng hợp đầy đủ các **Prompt chuẩn theo thứ tự thực hiện** để bạn gửi cho Claude AI trong VS Code. Quy trình được chia thành 2 giai đoạn:

1. **Giai đoạn 1 (Tính năng):** Bổ sung tính năng Ký tên điện tử (E-Signature) và đồng bộ bảng chỉnh Watermark sang màn Công cụ PDF.
2. **Giai đoạn 2 (Làm mới toàn diện giao diện - UI/UX Redesign):** Xây dựng Design System chuẩn đẹp và nâng cấp toàn bộ các màn hình theo phong cách hiện đại (tương tự CamScanner, Adobe Scan).

> **Lưu ý quan trọng khi chạy với Claude:**
>
> - Mở **một phiên chat mới (New Chat)** cho mỗi bước để tránh đầy bộ nhớ ngữ cảnh (Context Limit) và giúp Claude tập trung 100% độ chính xác.
> - Sau mỗi bước, luôn kiểm tra `flutter analyze` và `flutter test` để đảm bảo không phát sinh lỗi hay phá vỡ logic cũ.

---

## GIAI ĐOẠN 1: HOÀN THIỆN TÍNH NĂNG CÒN THIẾU

### Bước 1: Bổ sung Ký tên điện tử (E-Signature) & Đồng bộ Watermark

**Mục tiêu:** Hoàn thiện mảnh ghép cuối cùng của bộ công cụ văn phòng và đồng nhất giao diện đóng dấu giữa các màn hình.

```text
Hãy bổ sung tính năng "Ký tên điện tử (E-Signature)" hoàn toàn offline vào ứng dụng Flutter PDF của tôi, tuân thủ kiến trúc Clean Architecture hiện tại của dự án (như mô tả trong ARCHITECTURE.md) và tích hợp mượt mà với cả 2 luồng: màn hình chỉnh sửa trang quét (Document Scanner) và màn hình Công cụ PDF.

Yêu cầu chi tiết các thành phần cần xây dựng:

1. Màn hình Tạo & Quản lý Chữ ký (Signature Pad & Library):
   - Xây dựng bằng `CustomPainter` thuần hỗ trợ vẽ nét chữ ký mượt mà theo tốc độ vuốt (mô phỏng nét thanh nét đậm tự nhiên).
   - Cung cấp tùy chọn:
     + Chọn màu mực: Đen, Xanh bút bi (#0033CC), Đỏ.
     + Điều chỉnh độ dày nét bút (Stroke width).
     + Nút Hoàn tác (Undo nét vừa vẽ) và Xóa làm lại (Clear).
   - Lưu trữ chữ ký: Xuất chữ ký ra file ảnh PNG có nền trong suốt (tự động crop sát viền chữ ký để không bị khoảng trắng thừa) và lưu vào thư mục nội bộ của ứng dụng để người dùng tái sử dụng cho các lần ký sau (hỗ trợ lưu nhiều chữ ký và xóa chữ ký cũ).

2. Widget Tương tác Chèn Chữ ký lên Tài liệu (Interactive Signature Overlay):
   - Khi người dùng chọn một chữ ký từ thư viện (hoặc vừa vẽ xong), chữ ký xuất hiện dưới dạng một lớp phủ (Overlay) trên trang tài liệu hiện tại.
   - Hỗ trợ đầy đủ thao tác cảm ứng trực quan:
     + Kéo thả (Drag) để di chuyển vị trí chữ ký trên trang.
     + Kéo góc hoặc dùng 2 ngón tay (Pinch/Scale & Rotate) để phóng to, thu nhỏ và xoay góc chữ ký.
     + Nút xóa nhanh (dấu X ở góc khung) nếu người dùng muốn hủy chèn.

3. Gộp chữ ký vào tài liệu (Flatten & Export):
   - Tính toán chính xác tỷ lệ tọa độ (Normalized coordinates 0.0 -> 1.0) giữa khung hiển thị trên màn hình và kích thước pixel thực tế của ảnh/trang PDF để chữ ký không bị lệch vị trí khi xuất file.
   - Hỗ trợ gộp (Flatten) chữ ký trực tiếp lên pixel ảnh (dùng chung luồng xử lý ảnh hiện có) khi xuất PDF, PDF tìm kiếm được hoặc JPG.
   - Cho phép chèn chữ ký lên bất kỳ trang nào của file PDF có sẵn trong màn hình "Công cụ PDF" và lưu thành file PDF mới.

4. Đồng bộ bảng Watermark:
   - Thay thế ô nhập Watermark cũ ở màn hình "Công cụ PDF" bằng widget bảng chỉnh Watermark mới (có đủ tùy chọn chữ, màu, độ mờ, cỡ chữ, góc xoay, lặp/góc) đang dùng bên màn hình quét.

5. Kiểm thử & Tài liệu:
   - Viết Unit Test kiểm tra logic: tự động crop khoảng trắng ảnh chữ ký, lưu/xóa chữ ký trong thư mục tạm, và tính toán quy đổi tọa độ chữ ký từ màn hình sang pixel ảnh gốc.
   - Cập nhật bổ sung sơ đồ file mới và mô tả tính năng vào `README.md` và `ARCHITECTURE.md`.
   - Đảm bảo `flutter analyze` sạch và toàn bộ test cũ + mới đều pass.
```

---

## GIAI ĐOẠN 2: LÀM MỚI TOÀN DIỆN GIAO DIỆN (UI/UX REDESIGN)

### Bước 2: Dựng Bộ khung Design System & Các Widget dùng chung

**Mục tiêu:** Ép Claude tạo ra bộ quy chuẩn màu sắc, icon, font chữ, nút bấm, thẻ Card và BottomSheet chuẩn đẹp trước. Chưa sửa vội các màn hình tính năng để AI tập trung 100% vào thẩm mỹ.

```text
Tôi muốn làm lại toàn bộ giao diện (UI/UX Redesign) cho ứng dụng Flutter PDF & Document Scanner này theo phong cách hiện đại, tinh tế, sắc nét chuẩn Material 3 / iOS HIG (tương tự Adobe Scan và CamScanner).

Ở bước này, HÃY CHỈ TẠO BỘ DESIGN SYSTEM VÀ CÁC COMPONENT DÙNG CHUNG trong thư mục `lib/core/theme/` và `lib/core/widgets/`, chưa sửa vào các màn hình tính năng vội:

1. Cài đặt Icon & Cấu hình Theme (`app_theme.dart`, `app_colors.dart`, `app_text_styles.dart`):
   - Thêm package `lucide_icons_flutter` (hoặc dùng bộ icon bo tròn hiện đại) vào `pubspec.yaml` để giao diện sắc nét.
   - **Bảng màu Light Mode (Dùng cho Trang chủ, Danh sách file, Cài đặt):**
     + Nền chính (Background): Xám ngọc trai siêu nhẹ `#F6F8FB` (giúp các thẻ trắng nổi bật lên mà không cần đổ bóng nặng).
     + Bề mặt thẻ (Surface/Card): Trắng tinh `#FFFFFF` kết hợp viền siêu mảnh `1px` màu `#E5E9F0`.
     + Màu chủ đạo (Primary): Xanh dương hiện đại `#2563EB` (gradient nhẹ sang `#1D4ED8` cho các nút chính).
     + Màu nhấn tính năng (Pastel Icon Backgrounds): Xanh dương nhạt `#EFF6FF` (icon `#2563EB`), Cam nhạt `#FFF7ED` (icon `#EA580C`), Tím nhạt `#F5F3FF` (icon `#7C3AED`), Xanh ngọc nhạt `#F0FDFA` (icon `#0D9488`).
   - **Bảng màu Dark Studio Mode (Dùng riêng cho khu vực Quét, Chỉnh 4 góc, Bút xóa, Ký tên):**
     + Nền tối sâu `#0B0F19`, thanh công cụ `#151C2C`, chữ trắng `#F8FAFC` giúp làm nổi bật tuyệt đối trang giấy tài liệu màu trắng.
   - **Typography:** Cấu hình `TextTheme` phân cấp rõ ràng (Tiêu đề lớn đậm nét, Tiêu đề thẻ vừa vặn, Chữ mô tả phụ màu `#64748B`).

2. Tạo bộ Widget dùng chung chuẩn đẹp (`lib/core/widgets/`):
   - `AppPrimaryButton`: Nút bấm bo góc `14px`, chiều cao chuẩn `52px`, có hiệu ứng nhấn mượt mà và hỗ trợ trạng thái loading.
   - `ToolGridItem`: Ô công cụ dạng bo góc `16px`, nền trắng viền mảnh, bên trong có hộp vuông bo góc `12px` chứa icon màu pastel ở trên và nhãn tên tính năng căn giữa ở dưới (tối đa 2 dòng, không bao giờ tràn chữ).
   - `AppBottomSheet`: Khung BottomSheet chuẩn bo góc trên `24px`, có thanh nắm kéo (drag handle) màu xám ở chính giữa phía trên, thay thế hoàn toàn cho các `AlertDialog` mặc định.
   - `EmptyStateWidget`: Giao diện hiển thị khi danh sách trống (có vòng tròn icon cách điệu đẹp mắt, tiêu đề, mô tả ngắn gọn và nút hành động chính).

Hãy tạo đầy đủ các file trên, đảm bảo `flutter analyze` sạch sẽ và sẵn sàng để áp dụng cho toàn bộ app ở bước tiếp theo.
```

---

### Bước 3: Làm mới "Màn hình Chính (Home), Công cụ PDF & Quản lý File"

**Mục tiêu:** Thay đổi diện mạo ngay khi mở app – tạo ấn tượng chuyên nghiệp, dễ thao tác một tay.

```text
Bây giờ hãy áp dụng bộ Design System vừa tạo ở bước trước để thiết kế lại toàn diện khu vực Trang chủ, Công cụ PDF và Danh sách tài liệu (tuyệt đối giữ nguyên toàn bộ logic nghiệp vụ và hệ thống quảng cáo thưởng hiện có):

1. Thanh điều hướng dưới cùng (Bottom Navigation Bar) tinh gọn:
   - Thiết kế thanh Navigation bar hiện đại với 3 tab chính: **Trang chủ (Home)**, **Tài liệu (Files)**, và **Công cụ (Tools)** (hoặc 2 tab + 1 nút Camera nổi bật ở giữa tùy theo luồng hiện tại của app sao cho hợp lý nhất).
   - Sử dụng bộ icon sắc nét vừa cài đặt, có trạng thái Active rõ ràng.

2. Màn hình Trang chủ (Home Dashboard):
   - **Header:** Lời chào gọn gàng + Nút trạng thái gói Pro/Mở khóa (hiển thị thời gian dùng thử còn lại từ quảng cáo thưởng dưới dạng một chiếc thẻ nhỏ/badge tinh tế, dễ nhìn).
   - **Hero Action Cards (2 nút hành động lớn trên cùng):**
     + Card lớn bên trái (Màu xanh Primary Gradient): **"Quét tài liệu"** với icon máy quét nổi bật và dòng phụ *"Chụp & làm nét tự động"*.
     + Card bên phải (Màu xanh ngọc hoặc trắng viền nổi): **"Quét CCCD / Thẻ"** với icon thẻ căn cước và dòng phụ *"Ghép 2 mặt chuẩn A4"*.
   - **Khu vực Công cụ nhanh (Quick Tools):** Hiển thị 8 công cụ PDF & Scan phổ biến nhất (Gộp PDF, Tách PDF, Nén PDF, Ghép ảnh CCCD, Chuyển ảnh sang PDF, Đóng dấu Watermark, Ký tên, Trích xuất chữ OCR) bằng widget `ToolGridItem` theo lưới 4 cột cân đối.
   - **Danh sách Tài liệu gần đây (Recent Files):** Hiển thị dạng Card ngang gọn gàng gồm: Ảnh thu nhỏ (Thumbnail) của trang đầu tiên bên trái (bo góc `8px`, có viền mảnh), ở giữa là Tên file đậm + Ngày giờ & dung lượng file, bên phải là nút `3 chấm` mở `AppBottomSheet` chứa các thao tác (Xem, Đổi tên, Chia sẻ, Đóng dấu, Xóa).

3. Màn hình Công cụ PDF (Gộp, Tách, Nén, CCCD, Watermark, Ký tên...):
   - Đồng bộ toàn bộ các màn hình công cụ phụ sang giao diện mới: thẻ chọn file có vùng nét đứt (Dashed border) hiện đại để thêm file/ảnh, thanh tiến trình xử lý mượt mà, và màn hình thông báo hoàn thành đẹp mắt (hiển thị kích thước file trước/sau khi nén hoặc nút Mở/Chia sẻ file ngay lập tức).

Hãy cập nhật code cho các màn hình trên, chạy `flutter analyze` và `flutter test` để kiểm tra lỗi.
```

---

### Bước 4: Làm mới "Studio Chỉnh sửa Tài liệu (Scan Editor, Chỉnh 4 góc, Bút xóa, Đóng dấu, OCR)"

**Mục tiêu:** Biến khu vực chỉnh sửa ảnh thành một studio chuyên nghiệp trên nền tối (Dark Studio Mode), các bảng điều khiển trượt mượt mà.

```text
Cuối cùng, hãy áp dụng **Dark Studio Theme** (từ Design System) để nâng cấp toàn bộ khu vực Quét và Chỉnh sửa tài liệu (Scan Editor, Chỉnh 4 góc, Bút xóa, Đóng dấu, OCR, Ký tên) đạt đẳng cấp như CamScanner:

1. Màn hình Chỉnh sửa Trang quét (Scan Editor):
   - **Top Bar tối giản:** Nút Quay lại, Bộ đếm trang dạng viên thuốc nổi (`Trang 1 / 4`), nút Thêm trang (`+`), và nút **"Xuất file"** nổi bật ở góc phải.
   - **Khu vực hiển thị ảnh trung tâm:** Nền tối `#0B0F19`, trang tài liệu nằm chính giữa với khoảng cách lề thoáng đãng, hỗ trợ vuốt ngang chuyển trang mượt mà và chụm 2 ngón tay để phóng to xem chi tiết.
   - **Bottom Toolbar dạng cuộn ngang:** Các nút công cụ có icon sắc nét phía trên và chữ nhỏ gọn phía dưới (Chỉnh 4 góc, Bộ lọc, Xoay, Bút xóa, Đóng dấu, Ký tên, OCR).
   - **Bảng điều khiển trượt (Tool Control Panels):** Khi bấm vào từng công cụ:
     + *Bộ lọc (Filters):* Hiển thị dải cuộn ngang các ô vuông **ảnh xem trước thu nhỏ (Live Thumbnail Preview)** cho từng bộ lọc (Gốc, Magic Color, Đen trắng, Làm sáng...) thay vì chỉ hiện chữ, có viền xanh đánh dấu bộ lọc đang chọn.
     + *Độ sáng / Tương phản:* Thanh trượt (Slider) mảnh hiện đại kèm thông số phần trăm rõ ràng.
     + *Bảng Đóng dấu (Watermark) & Ký tên:* Thiết kế gọn trong `AppBottomSheet` nền tối, các nút chọn màu dạng vòng tròn màu trực quan, có khung xem trước trực tiếp (Live Preview).

2. Màn hình Chỉnh 4 góc (`scan_perspective_screen.dart`) & Bút xóa:
   - Làm đẹp 4 điểm kéo góc: thiết kế dạng vòng tròn tâm ngắm (Crosshair/Target ring) màu xanh sáng có độ tương phản cao trên mọi nền giấy, kèm kính lúp phóng to nhẹ vùng góc đang kéo để người dùng căn chuẩn từng milimet.
   - Thanh công cụ Bút xóa: hiển thị vòng tròn minh họa kích thước đầu cọ trực tiếp khi kéo thanh trượt cỡ cọ, nút Hoàn tác (Undo) đặt ở vị trí dễ bấm.

3. Màn hình Kết quả OCR:
   - Chia đôi hoặc dạng thẻ sạch sẽ: phía trên cho phép xem lại ảnh gốc, phía dưới là khung văn bản trích xuất dễ đọc, đi kèm dải nút hành động nhanh phía dưới cùng: **Sao chép**, **Lưu .TXT**, và **Xuất PDF tìm kiếm được**.

Hãy hoàn thiện toàn bộ các màn hình này, cập nhật `ARCHITECTURE.md` nếu có thay đổi cấu trúc UI, kiểm tra lại `flutter analyze` và chạy toàn bộ bộ test để đảm bảo không phá vỡ bất kỳ logic nào.
```

---

## GIAI ĐOẠN 3: CHECKLIST KIỂM TRA TRƯỚC KHI ĐÓNG GÓI RELEASE

- [ ] **Chuyển cờ quảng cáo:** Đặt `AppConstants.fullAccessTrial = false` trong `app_constants.dart`.
- [ ] **Test trên điện thoại thật:**
  - [ ] Kiểm tra tốc độ nắn 4 góc, bút xóa và đóng dấu với ảnh độ phân giải cao (12MP–48MP) xem có giật lag UI không.
  - [ ] Xuất thử **PDF tìm kiếm được (Searchable PDF)** có dấu tiếng Việt, mở bằng trình đọc PDF để kiểm tra khả năng bôi đen và tìm kiếm từ khóa có dấu.
  - [ ] Kiểm tra cảm ứng bút xóa và kéo thả chữ ký bằng ngón tay trên màn hình cảm ứng thật.
  - [ ] Kiểm tra quyền truy cập Camera và lưu file ra thư mục thiết bị trên Android 13/14+.




Tại màn hình xem trước của trình chỉnh sửa quét tài liệu (Scan Editor), hiện tại các chữ ký đã chèn chỉ hiển thị dưới dạng nhãn chữ "N chữ ký" chứ chưa hiện hình ảnh chữ ký trực tiếp trên trang.

Hãy cập nhật phần hiển thị ảnh xem trước này như sau:

1. Sử dụng widget `Stack` (kết hợp `LayoutBuilder` hoặc `Positioned`) để vẽ đè trực tiếp các hình ảnh chữ ký (PNG) đã đặt của trang đó lên trên ảnh tài liệu xem trước theo đúng tọa độ tỷ lệ chuẩn hóa (0.0 -> 1.0), kích thước và góc xoay đã lưu.
2. Lớp hiển thị chữ ký trên màn hình xem trước này ở chế độ chỉ đọc (`IgnorePointer`), không làm ảnh hưởng đến thao tác vuốt chuyển trang hay phóng to thu nhỏ của người dùng.
3. Giữ nguyên cơ chế tự động xóa chữ ký khi người dùng thực hiện Xoay, Cắt hoặc Chỉnh 4 góc (có thể thêm một thông báo `SnackBar` ngắn gọn báo *"Đã xóa chữ ký do thay đổi khung trang"* để người dùng biết).
4. Đảm bảo `flutter analyze` sạch sẽ và toàn bộ unit test hiện tại vẫn pass.
