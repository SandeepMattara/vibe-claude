package com.hdc.leicalook.ads

import android.app.Activity
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import com.hdc.leicalook.BuildConfig
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Quảng cáo: đồng ý quyền riêng tư (UMP) → khởi tạo SDK → banner / video thưởng / native.
 * Số ảnh đã xuất được lưu ngay trong máy (SharedPreferences) nên không mất khi thoát app.
 * Sau mỗi [EXPORTS_PER_VIDEO] ảnh, app khoá xuất ảnh cho tới khi người dùng xem xong một video;
 * xem xong mới reset bộ đếm và mở khoá. Nếu video không tải được thì không chặn.
 */
object Ads {
    const val EXPORTS_PER_VIDEO = 5
    private const val K_COUNT = "exportCount"
    private const val K_SHOWN = "videosShown"
    private const val K_SINCE = "sinceVideo"
    private const val K_LOCKED = "locked"

    var canShowAds by mutableStateOf(false); private set
    var showRewardPrompt by mutableStateOf(false)
    var privacyOptionsRequired by mutableStateOf(false); private set

    private val started = AtomicBoolean(false)
    private var rewarded: RewardedAd? = null
    private var loadingRewarded = false
    private var promptWhenReady = false
    private var lastLoadFailed = false
    private lateinit var app: Context

    private val sp get() = app.getSharedPreferences("ads", Context.MODE_PRIVATE)
    val exportCount get() = sp.getInt(K_COUNT, 0)
    val videosShown get() = sp.getInt(K_SHOWN, 0)

    /** Đang bị khoá xuất ảnh cho tới khi xem xong video (lưu trong máy). */
    val locked get() = sp.getBoolean(K_LOCKED, false)
    private val sinceVideo get() = sp.getInt(K_SINCE, 0)

    fun bannerReserved() = false

    fun init(context: Context) {
        app = context.applicationContext
    }

    fun start(activity: Activity) { /* ads disabled */ }

    fun showPrivacyOptions(activity: Activity) { }

    private fun loadRewarded() { }

    fun recordExport() { }

    fun showIfDue() { }

    fun gateExport(): Boolean = true

    fun presentRewarded(activity: Activity) { }
}
