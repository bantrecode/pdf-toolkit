# Cấu hình từ xa (`remote_config.json`)

File `remote_config.json` ở thư mục gốc nhánh `main` được app tải ngầm (HTTPS, timeout 4 giây, tối đa 1 lần/giờ) và lưu cache. Sau khi commit, GitHub Raw cần khoảng 5 phút để cập nhật. Trường thiếu hoặc sai kiểu sẽ dùng giá trị mặc định cho riêng trường đó.

| Trường | Kiểu | Ý nghĩa |
|---|---|---|
| `schema_version` | số | Phiên bản cấu trúc file (hiện là 1) |
| `theme_preset` | `"default"` / `"tet"` / `"christmas"` | Tông màu chủ đạo; giá trị lạ dùng `default` |
| `splash_banner_url` | URL https | Ảnh màn chờ (dự phòng, app chưa có màn chờ riêng) |
| `home_banner_url` | URL https | Banner Trang chủ; rỗng thì ẩn |
| `home_banner_link` | URL https | Mở trình duyệt khi chạm banner (tuỳ chọn) |
| `trial_duration_hours` | số 1–168 | Số giờ mở khóa sau quảng cáo thưởng (mặc định 24) |
| `enable_ads` | bool | Bỏ trống: theo `AppConstants.fullAccessTrial`. `false`: dùng thử đầy đủ, không quảng cáo. `true`: bật giới hạn + quảng cáo |
| `maintenance_message` | chuỗi | Có nội dung thì hiện thẻ thông báo ở Trang chủ |
| `maintenance_blocking` | bool | `true`: chặn dùng app cho tới khi gỡ thông báo |
| `tools` | danh sách | Bố cục công cụ (bên dưới) |
| `app_update` | đối tượng | Thông tin cập nhật (bên dưới) |

## `tools`

Mỗi phần tử: `{ "id", "title"?, "badge"?, "is_visible"?, "order"? }`.

- `id` hợp lệ: `scan_doc`, `scan_id`, `images_to_pdf`, `ocr`, `merge_pdf`, `split_pdf`, `compress_pdf`, `organize_pdf`, `watermark`, `e_signature`, `pdf_tools`. Id lạ bị bỏ qua.
- `badge`: `"MỚI"`, `"HOT"` hoặc `"PRO"`.
- `is_visible: false` để ẩn. Công cụ không được nhắc tới vẫn hiện theo mặc định.
- `order`: số nhỏ hiển thị trước. Công cụ không có `order` dùng số thứ tự mặc định (0, 1, 2...) trong danh sách, nên hãy đặt `order` cho cả nhóm cần sắp xếp.

## `app_update`

`enabled` (bool, `false` để tắt hẳn tự cập nhật), `latest_version` (ví dụ `"1.2.0+3"`), `min_supported_version` (thấp hơn thì bắt buộc cập nhật), `release_notes` (danh sách chuỗi).

## Ví dụ cấu hình Tết

```json
{ "schema_version": 1, "theme_preset": "tet", "maintenance_message": "Chúc mừng năm mới!" }
```
