package com.hung.notificationhub.util

/** Nhận diện tin giống mã OTP/xác thực bằng từ khoá + dãy 4–8 chữ số. */
object OtpDetector {

    private val KEYWORDS = Regex(
        "otp|verification|verify|security code|passcode|one[- ]time|login code|auth|" +
            "xác thực|xác minh|xác nhận|mã bảo mật|mã đăng nhập|mã kích hoạt|mật khẩu một lần|" +
            "mã otp|mã xác|\\bcode\\b",
        RegexOption.IGNORE_CASE,
    )
    private val DIGITS = Regex("(?<![\\d.,])\\d{4,8}(?![\\d.,])")
    private val GOOGLE_STYLE = Regex("\\bG-\\d{5,8}\\b")

    fun looksLikeOtp(content: String): Boolean =
        GOOGLE_STYLE.containsMatchIn(content) ||
            (DIGITS.containsMatchIn(content) && KEYWORDS.containsMatchIn(content))

    /** Che dãy số trong tin OTP (dùng trước khi gửi đi tóm tắt ở giai đoạn 2). */
    fun redact(content: String): String =
        if (looksLikeOtp(content)) DIGITS.replace(content, "••••") else content
}
