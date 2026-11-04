package com.hdc.leicalook.ads

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.material3.MaterialTheme
import androidx.compose.foundation.background
import com.google.android.gms.ads.AdListener
import com.google.android.gms.ads.AdLoader
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import com.hdc.leicalook.BuildConfig

/** Thanh banner cố định phía dưới (chỗ được giữ sẵn từ đầu để màn hình không bị giật khi banner xuất hiện). */
@Composable
fun AdBannerBar() {
    if (!Ads.bannerReserved()) return
    val ctx = LocalContext.current
    val widthDp = LocalConfiguration.current.screenWidthDp
    val size = remember(widthDp) { AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(ctx, widthDp) }
    Box(Modifier.fillMaxWidth().height(size.height.dp).background(MaterialTheme.colorScheme.surface)) {
        if (Ads.canShowAds) {
            val view = remember(widthDp) {
                AdView(ctx).apply { setAdSize(size); adUnitId = BuildConfig.BANNER_ID; loadAd(AdRequest.Builder().build()) }
            }
            DisposableEffect(view) { onDispose { view.destroy() } }
            AndroidView(factory = { view }, modifier = Modifier.fillMaxWidth().height(size.height.dp))
        }
    }
}

/** Kho quảng cáo native theo vị trí (slot): mỗi vị trí tải một lần, cuộn lên xuống không phải tải lại. */
object NativeAdPool {
    private val ads = HashMap<Int, androidx.compose.runtime.MutableState<NativeAd?>>()
    private val loading = HashSet<Int>()

    fun state(slot: Int) = ads.getOrPut(slot) { mutableStateOf(null) }

    fun load(ctx: Context, slot: Int) {
        if (!Ads.canShowAds || state(slot).value != null || !loading.add(slot)) return
        AdLoader.Builder(ctx.applicationContext, BuildConfig.NATIVE_ID)
            .forNativeAd { n -> state(slot).value = n; loading.remove(slot) }
            .withAdListener(object : AdListener() { override fun onAdFailedToLoad(e: LoadAdError) { loading.remove(slot) } })
            .build().loadAd(AdRequest.Builder().build())
    }
}

/** Quảng cáo native ở vị trí [slot] trong danh sách Bộ lọc, dựng bằng view thường theo giao diện tối của app. */
@Composable
fun NativeAdCard(slot: Int, modifier: Modifier = Modifier) {
    if (!Ads.canShowAds) return
    val ctx = LocalContext.current
    androidx.compose.runtime.LaunchedEffect(slot, Ads.canShowAds) { NativeAdPool.load(ctx, slot) }
    val n = NativeAdPool.state(slot).value ?: return
    AndroidView(factory = { c -> buildNativeView(c) }, update = { v -> bindNative(v as NativeAdView, n) }, modifier = modifier.fillMaxWidth())
}

private fun dp(c: Context, v: Int) = (v * c.resources.displayMetrics.density).toInt()

private fun buildNativeView(c: Context): NativeAdView {
    val root = NativeAdView(c)
    val col = LinearLayout(c).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(c, 12), dp(c, 10), dp(c, 12), dp(c, 12))
        background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.parseColor("#1F1F1F")); cornerRadius = dp(c, 14).toFloat() }
    }
    val head = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
    val icon = ImageView(c).apply { id = View.generateViewId(); layoutParams = LinearLayout.LayoutParams(dp(c, 40), dp(c, 40)).apply { marginEnd = dp(c, 10) } }
    val titles = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f) }
    val badge = TextView(c).apply {
        text = "Ad"; textSize = 10f; setTextColor(Color.BLACK); setTypeface(typeface, Typeface.BOLD)
        setBackgroundColor(Color.parseColor("#FFC107")); setPadding(dp(c, 5), dp(c, 1), dp(c, 5), dp(c, 1))
        layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
    }
    val headline = TextView(c).apply { id = View.generateViewId(); textSize = 15f; setTextColor(Color.WHITE); setTypeface(typeface, Typeface.BOLD); maxLines = 1 }
    val body = TextView(c).apply { id = View.generateViewId(); textSize = 12f; setTextColor(Color.parseColor("#A6A6A6")); maxLines = 2 }
    titles.addView(headline); titles.addView(body)
    head.addView(icon); head.addView(titles); head.addView(badge)
    val media = MediaView(c).apply { id = View.generateViewId(); layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(c, 150)).apply { topMargin = dp(c, 8) } }
    val cta = Button(c).apply {
        id = View.generateViewId(); textSize = 13f; setTextColor(Color.WHITE); isAllCaps = false
        background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.parseColor("#E2001A")); cornerRadius = dp(c, 10).toFloat() }
        layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(c, 40)).apply { topMargin = dp(c, 8) }
    }
    col.addView(head); col.addView(media); col.addView(cta)
    root.addView(col, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
    root.iconView = icon; root.headlineView = headline; root.bodyView = body; root.mediaView = media; root.callToActionView = cta
    return root
}

private fun bindNative(v: NativeAdView, ad: NativeAd) {
    (v.headlineView as TextView).text = ad.headline
    (v.bodyView as TextView).apply { text = ad.body; visibility = if (ad.body == null) View.GONE else View.VISIBLE }
    (v.callToActionView as Button).apply { text = ad.callToAction; visibility = if (ad.callToAction == null) View.GONE else View.VISIBLE }
    (v.iconView as ImageView).apply { if (ad.icon != null) { setImageDrawable(ad.icon!!.drawable); visibility = View.VISIBLE } else visibility = View.GONE }
    ad.mediaContent?.let { v.mediaView?.mediaContent = it }
    v.setNativeAd(ad)
}
