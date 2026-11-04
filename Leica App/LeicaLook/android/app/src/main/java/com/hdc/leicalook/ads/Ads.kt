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

    /** Banner luôn hiện, không bao giờ tự tắt; chỗ được giữ sẵn từ đầu để không giật layout. */
    fun bannerReserved() = true

    fun init(context: Context) {
        app = context.applicationContext
    }

    fun start(activity: Activity) {
        if (!started.compareAndSet(false, true)) return
        val info = UserMessagingPlatform.getConsentInformation(activity)
        val params = ConsentRequestParameters.Builder().setTagForUnderAgeOfConsent(false).build()
        info.requestConsentInfoUpdate(activity, params, {
            UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) {
                afterConsent(activity)
            }
        }, {
            afterConsent(activity)      // lỗi mạng: vẫn thử, canRequestAds quyết định
        })
    }

    private fun afterConsent(activity: Activity) {
        val info = UserMessagingPlatform.getConsentInformation(activity)
        privacyOptionsRequired = info.privacyOptionsRequirementStatus ==
            com.google.android.ump.ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
        if (!info.canRequestAds()) return
        MobileAds.initialize(activity) {
            canShowAds = true
            loadRewarded()
        }
    }

    fun showPrivacyOptions(activity: Activity) {
        UserMessagingPlatform.showPrivacyOptionsForm(activity) { }
    }

    // ------------------------------------------------------------------ video thưởng

    private fun loadRewarded() {
        if (!canShowAds || rewarded != null || loadingRewarded) return
        loadingRewarded = true
        RewardedAd.load(app, BuildConfig.REWARDED_ID, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
            override fun onAdLoaded(ad: RewardedAd) {
                rewarded = ad; loadingRewarded = false; lastLoadFailed = false
                if (promptWhenReady && locked) { promptWhenReady = false; showRewardPrompt = true }
            }
            override fun onAdFailedToLoad(e: LoadAdError) { rewarded = null; loadingRewarded = false; lastLoadFailed = true; promptWhenReady = false }
        })
    }

    /** Gọi sau mỗi lần xuất ảnh thành công: đủ [EXPORTS_PER_VIDEO] ảnh thì khoá cho tới khi xem video. */
    fun recordExport() {
        val since = sinceVideo + 1
        sp.edit().putInt(K_COUNT, exportCount + 1).putInt(K_SINCE, since).apply()
        if (since >= EXPORTS_PER_VIDEO) sp.edit().putBoolean(K_LOCKED, true).apply()
        loadRewarded()
    }

    /** Gọi khi người dùng đã đóng thông báo "Đã lưu": đang khoá thì buộc xem video (chỉ khi video đã sẵn sàng). */
    fun showIfDue() {
        if (!locked) return
        if (rewarded != null) showRewardPrompt = true else { promptWhenReady = true; loadRewarded() }
    }

    /**
     * Có cho xuất ảnh không? Đang khoá: video sẵn sàng → hiện lời mời bắt buộc và chặn; video đang tải → chặn
     * và tự hiện lời mời khi tải xong. Chỉ cho qua khi quảng cáo không dùng được (chưa bật, hết quảng cáo, mất mạng).
     */
    fun gateExport(): Boolean {
        if (!locked || !canShowAds) return true
        if (rewarded != null) { showRewardPrompt = true; return false }
        if (loadingRewarded) { promptWhenReady = true; return false }
        if (lastLoadFailed) { loadRewarded(); return true }
        promptWhenReady = true
        loadRewarded()
        return false
    }

    fun presentRewarded(activity: Activity) {
        val ad = rewarded ?: return
        rewarded = null
        var earned = false
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() {
                if (!earned && locked) promptWhenReady = true      // đóng sớm: phải xem lại
                loadRewarded()
            }
            override fun onAdFailedToShowFullScreenContent(e: AdError) {
                if (locked) promptWhenReady = true
                loadRewarded()
            }
        }
        ad.show(activity) {
            earned = true
            // xem xong mới reset bộ đếm và mở khoá
            sp.edit().putInt(K_SHOWN, videosShown + 1).putInt(K_SINCE, 0).putBoolean(K_LOCKED, false).apply()
        }
    }
}
