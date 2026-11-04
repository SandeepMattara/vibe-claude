package com.hdc.leicalook.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** Ngôn ngữ giao diện (đổi ngay trong app, không cần khởi động lại). Khoá dịch là văn bản tiếng Việt. */
object Lang {
    var code by mutableStateOf("vi")
    val isEn get() = code == "en"

    private val extra = hashMapOf(
        "Chọn ảnh từ thư viện" to "Choose from library",
        "Chọn từ file (giữ nguyên EXIF/GPS)" to "Choose from files (keeps EXIF/GPS)",
        "Chọn ảnh, chọn filter, lưu. Mọi thứ xử lý ngay trên máy." to "Pick a photo, pick a filter, save. Everything is processed on your device.",
        "Chọn ảnh" to "Choose photo",
        "Đổi ảnh" to "Change photo",
        "Ảnh gốc" to "Original",
        "Giữ ảnh để xem gốc" to "Hold to see original",
        "Cường độ" to "Strength",
        "Chỉnh lại" to "Fine-tune",
        "Lưu ảnh" to "Save photo",
        "Ngôn ngữ" to "Language",
        "Đang chuẩn bị video, vui lòng thử lại sau vài giây" to "Preparing the video, please try again in a few seconds",
        "Đang xử lý ảnh độ phân giải cao…" to "Processing the high-resolution photo…",
        "Giữ để xem Gốc" to "Hold to see Original",
        "Vừa khung" to "Fit",
        "Chụm 2 ngón để zoom · Kéo để di chuyển · Chạm đúp để phóng/thu" to "Pinch to zoom · Drag to move · Double-tap to zoom in/out",
        "Xem toàn màn hình" to "Full screen",
        "Tuỳ chỉnh" to "Custom",
        "Gốc" to "Original",
        "Tìm filter" to "Search filters",
        "Mở" to "Open",
        "Ẩn" to "Hide",
        "Cơ bản" to "Basic",
        "Chi tiết" to "Detail",
        "Hiệu ứng" to "Effects",
        "Đường cong" to "Curves",
        "Profile màu" to "Color profile",
        "Nhóm mới" to "New group",
        "Tên filter" to "Filter name",
        "Tên nhóm mới" to "New group name",
        "Lưu thành filter mới" to "Save as new filter",
        "chỉnh" to "tuned",
        "Hãy chọn một filter trước" to "Pick a filter first",
        "Không đọc được ảnh này" to "Couldn't read this photo",
        "Chỉnh lại" to "Fine-tune",
        "Quyền riêng tư quảng cáo" to "Ad privacy options",
        "Đã lưu ảnh ✓" to "Photo saved ✓",
        "Lưu ảnh thất bại" to "Save failed",
        "Xem ảnh" to "View photo",
        "Để sau" to "Not now",
        "Xem video" to "Watch video",
        "Ủng hộ ứng dụng" to "Support the app",
        "Ảnh được lưu vào Thư viện, album “LeicaLook” (Pictures/LeicaLook). Ảnh gốc không bị thay đổi." to "Saved to your Gallery, album “LeicaLook” (Pictures/LeicaLook). Your original is unchanged.",
        "Ảnh gốc không bị ảnh hưởng. Hãy thử lại; nếu ảnh rất lớn, thử đóng bớt app khác." to "Your original is unaffected. Try again; if the photo is very large, close other apps first.",
        "Bạn đã xuất %lld ảnh. Hãy xem một video ngắn để tiếp tục xuất ảnh." to "You've exported %lld photos. Please watch a short video to keep exporting.",
        "Bạn đã xuất %lld ảnh. Hãy xem một video ngắn để tiếp tục xuất ảnh — banner quảng cáo cũng sẽ được ẩn trong %lld phút." to "You've exported %lld photos. Please watch a short video to keep exporting — the banner ad will also be hidden for %lld minutes.",
        "Bạn đã xuất %lld ảnh. Xem một video ngắn để ủng hộ ứng dụng — banner quảng cáo sẽ được ẩn trong %lld phút." to "You've exported %lld photos. Watch a short video to support the app — the banner ad will be hidden for %lld minutes.",
        "Filter có sẵn chỉ bị ẩn, có thể khôi phục trong Cài đặt." to "Built-in filters are only hidden; you can restore them in Settings.",
        "Ẩn “%@”?" to "Hide “%@”?",
        "Xoá “%@”?" to "Delete “%@”?",
        "Ngôn ngữ" to "Language",
        "Ảnh luôn được xử lý ở độ phân giải gốc, không resize, không làm mờ." to "Photos are always processed at their original resolution — no resizing, no blur.",
        "• Chỉnh ảnh và áp filter đều xử lý ngay trên máy.\n• Filter và cài đặt chỉ nằm trong bộ nhớ riêng của app; dùng Sao lưu để chuyển sang máy khác.\n• Ảnh của bạn không bao giờ được tải lên.\n• App có quảng cáo (Google AdMob); quảng cáo có thể dùng mã định danh quảng cáo của thiết bị theo lựa chọn của bạn." to "• Photo editing and filters all happen on your device.\n• Filters and settings stay in the app's private storage; use Backup to move to another device.\n• Your photos are never uploaded.\n• The app contains ads (Google AdMob); ads may use your device's advertising ID depending on your choices.",
    )

    fun tr(vi: String): String = if (code == "en") (EN_BASE[vi] ?: extra[vi] ?: vi) else vi
}

/** Dịch một văn bản tiếng Việt sang ngôn ngữ đang chọn (đọc state nên Compose tự vẽ lại khi đổi ngôn ngữ). */
fun L(vi: String): String = Lang.tr(vi)

/** Văn bản có chỗ trống: dùng %@ hoặc %lld trong khoá, giống bản iOS. */
fun Lp(vi: String, vararg args: Any?): String {
    var s = Lang.tr(vi)
    for (a in args) {
        val i = s.indexOf("%@").let { if (it >= 0) it else s.indexOf("%lld") }
        if (i < 0) break
        val len = if (s.startsWith("%@", i)) 2 else 4
        s = s.substring(0, i) + a.toString() + s.substring(i + len)
    }
    return s
}
