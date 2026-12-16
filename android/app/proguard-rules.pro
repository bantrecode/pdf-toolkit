# Chỉ dùng model nhận dạng chữ Latin; các model Trung/Nhật/Hàn/Devanagari là tuỳ chọn
# và không được đóng gói, nên bỏ qua cảnh báo thiếu lớp của R8.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
