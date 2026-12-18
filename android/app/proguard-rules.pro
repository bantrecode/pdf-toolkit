# Chỉ dùng model nhận dạng chữ Latin; các model Trung/Nhật/Hàn/Devanagari là tuỳ chọn
# và không được đóng gói, nên bỏ qua cảnh báo thiếu lớp của R8.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# R8 làm app crash lúc khởi động ("Failed to create an instance of WorkDatabase",
# "NoSuchMethodException ...Registrar.<init>"): giữ các lớp được tạo bằng reflection.
-keep class * extends androidx.room.RoomDatabase { <init>(...); }
-keep class androidx.work.** { *; }
-keep class androidx.startup.** { *; }
-keep class * implements androidx.startup.Initializer { <init>(...); }
-keep class com.google.mlkit.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(...); }
-keep class * implements com.google.android.gms.common.internal.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-dontwarn com.google.mlkit.**
