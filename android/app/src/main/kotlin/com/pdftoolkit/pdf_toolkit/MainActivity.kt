package com.pdftoolkit.pdf_toolkit

import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

/**
 * Bảo mật chạy ngầm: ẩn nội dung tài liệu khỏi ảnh xem trước ở màn hình
 * "ứng dụng gần đây". Vẫn chụp màn hình bình thường khi đang dùng app.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
    }

    // Android < 13 không có setRecentsScreenshotEnabled: che tạm khi app rời nền trước.
    override fun onPause() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
