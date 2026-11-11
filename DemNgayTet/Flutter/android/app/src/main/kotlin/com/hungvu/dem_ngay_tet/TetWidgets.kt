package com.hungvu.dem_ngay_tet

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.widget.RemoteViews
import java.util.Calendar
import java.util.TimeZone

/** Màu widget theo lựa chọn giao diện trong app (key `settings.theme` của shared_preferences). */
data class WidgetPalette(
    val bg: Int, val surface: Int, val ink: Int, val inkSoft: Int, val accent: Int, val onAccent: Int, val bgRes: Int,
)

object TetWidgets {
    private val PALETTES = mapOf(
        "light" to WidgetPalette(0xFFFFFBEA.toInt(), 0xFFFFF4CC.toInt(), 0xFF2B1D0A.toInt(), 0xFF6B5A3C.toInt(), 0xFFD98E04.toInt(), 0xFF3A2500.toInt(), R.drawable.widget_bg_light),
        "dark" to WidgetPalette(0xFF0B1424.toInt(), 0xFF14233D.toInt(), 0xFFF4F7FC.toInt(), 0xFFC3CEE0.toInt(), 0xFF4F8DF7.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_dark),
        "pink" to WidgetPalette(0xFFFFF5F8.toInt(), 0xFFFFE4EE.toInt(), 0xFF2A0F1A.toInt(), 0xFF6B3A4E.toInt(), 0xFFE91E63.toInt(), 0xFF1A0610.toInt(), R.drawable.widget_bg_pink),
        "blush" to WidgetPalette(0xFFFFF8FA.toInt(), 0xFFFFEEF3.toInt(), 0xFF2E1A22.toInt(), 0xFF7A5463.toInt(), 0xFFF48FB1.toInt(), 0xFF3B1424.toInt(), R.drawable.widget_bg_blush),
        "red" to WidgetPalette(0xFF1E0708.toInt(), 0xFF3A1013.toInt(), 0xFFFFF5F5.toInt(), 0xFFEBC6C6.toInt(), 0xFFEF5350.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_red),
        "purple" to WidgetPalette(0xFF140B24.toInt(), 0xFF26173F.toInt(), 0xFFF7F3FF.toInt(), 0xFFD3C8EC.toInt(), 0xFF8E5CF7.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_purple),
        "green" to WidgetPalette(0xFFF3FBF4.toInt(), 0xFFDFF3E3.toInt(), 0xFF13261A.toInt(), 0xFF3F5B47.toInt(), 0xFF43A047.toInt(), 0xFF0B1F0D.toInt(), R.drawable.widget_bg_green),
    )
    private val WEEKDAYS = arrayOf("CHỦ NHẬT", "THỨ HAI", "THỨ BA", "THỨ TƯ", "THỨ NĂM", "THỨ SÁU", "THỨ BẢY")

    fun palette(ctx: Context): WidgetPalette {
        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        var key = prefs.getString("flutter.settings.theme", "system") ?: "system"
        if (key == "system") {
            val night = ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            key = if (night == Configuration.UI_MODE_NIGHT_YES) "dark" else "light"
        }
        return PALETTES[key] ?: PALETTES.getValue("light")
    }

    /** Hôm nay theo giờ Việt Nam: (ngày, tháng, năm, thứ 1=CN). */
    private fun todayVn(): IntArray {
        val c = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh"))
        return intArrayOf(c.get(Calendar.DAY_OF_MONTH), c.get(Calendar.MONTH) + 1, c.get(Calendar.YEAR), c.get(Calendar.DAY_OF_WEEK))
    }

    /** (số ngày tới Tết, năm âm của Tết đó); 0 trong ba ngày Tết. */
    private fun daysToTet(d: Int, m: Int, y: Int): Pair<Int, Int> {
        val today = LunarCalc.jd(d, m, y)
        var tet = LunarCalc.tetJd(y)
        var year = y
        if (today >= tet + 3) { year = y + 1; tet = LunarCalc.tetJd(year) }
        return Pair(maxOf(0, tet - today), year)
    }

    private fun countdownText(days: Int, year: Int) =
        if (days == 0) "Chúc mừng năm mới!" else "Còn $days ngày tới Tết ${LunarCalc.yearCanChi(year)}"

    private fun openApp(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(ctx, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun buildSmall(ctx: Context): RemoteViews {
        val p = palette(ctx)
        val t = todayVn()
        val d = t[0]; val m = t[1]; val y = t[2]; val wd = t[3]
        val l = LunarCalc.fromSolar(d, m, y)
        val (days, ty) = daysToTet(d, m, y)
        return RemoteViews(ctx.packageName, R.layout.widget_small).apply {
            setInt(R.id.root, "setBackgroundResource", p.bgRes)
            setTextViewText(R.id.weekday, "${WEEKDAYS[wd - 1]} · $d/$m")
            setTextColor(R.id.weekday, p.inkSoft)
            setTextViewText(R.id.lunar_day, "${l.day}")
            setTextColor(R.id.lunar_day, p.accent)
            setTextViewText(R.id.lunar_month, "tháng ${l.month}${if (l.leap) " nhuận" else ""} · ${LunarCalc.yearCanChi(l.year)}")
            setTextColor(R.id.lunar_month, p.ink)
            setTextViewText(R.id.countdown, countdownText(days, ty))
            setTextColor(R.id.countdown, p.onAccent)
            setInt(R.id.countdown, "setBackgroundColor", p.accent)
            setOnClickPendingIntent(R.id.root, openApp(ctx))
        }
    }

    fun buildLarge(ctx: Context): RemoteViews {
        val p = palette(ctx)
        val t = todayVn()
        val d = t[0]; val m = t[1]; val y = t[2]
        val l = LunarCalc.fromSolar(d, m, y)
        val (days, ty) = daysToTet(d, m, y)
        val v = RemoteViews(ctx.packageName, R.layout.widget_large)
        v.setInt(R.id.root, "setBackgroundResource", p.bgRes)
        v.setTextViewText(R.id.title, "Tháng $m, $y")
        v.setTextColor(R.id.title, p.ink)
        val todayJd = LunarCalc.jd(d, m, y)
        v.setTextViewText(R.id.lunar_info,
            "Hôm nay ${l.day}/${l.month}${if (l.leap) " nhuận" else ""} âm lịch · năm ${LunarCalc.yearCanChi(l.year)}\nNgày ${LunarCalc.dayCanChi(todayJd)}")
        v.setTextColor(R.id.lunar_info, p.inkSoft)
        v.setTextViewText(R.id.countdown, if (days == 0) "Chúc mừng\nnăm mới!" else "Còn $days ngày\ntới Tết")
        v.setTextColor(R.id.countdown, p.onAccent)
        v.setInt(R.id.countdown, "setBackgroundColor", p.accent)
        for (i in 0 until 7) v.setTextColor(ctx.resources.getIdentifier("wh$i", "id", ctx.packageName), if (i == 6) p.accent else p.inkSoft)

        // Lưới 6×7 bắt đầu từ thứ Hai.
        val first = LunarCalc.jd(1, m, y)
        val offset = (first + 1) % 7 // jd%7: 0=T2 ... 6=CN
        val start = first - offset
        val nextMonth = if (m == 12) LunarCalc.jd(1, 1, y + 1) else LunarCalc.jd(1, m + 1, y)
        for (i in 0 until 42) {
            val jd = start + i
            val (sd, sm, sy) = LunarCalc.fromJd(jd)
            val ld = LunarCalc.fromSolar(sd, sm, sy)
            val inMonth = jd in first until nextMonth
            val sdId = ctx.resources.getIdentifier("sd$i", "id", ctx.packageName)
            val ldId = ctx.resources.getIdentifier("ld$i", "id", ctx.packageName)
            val cellId = ctx.resources.getIdentifier("cell$i", "id", ctx.packageName)
            v.setTextViewText(sdId, "$sd")
            v.setTextViewText(ldId, if (ld.day == 1) "${ld.day}/${ld.month}" else "${ld.day}")
            val isToday = jd == todayJd
            val sunday = i % 7 == 6
            val main = when { isToday -> p.onAccent; !inMonth -> p.inkSoft and 0x66FFFFFF; sunday -> p.accent; else -> p.ink }
            v.setTextColor(sdId, main)
            v.setTextColor(ldId, if (isToday) p.onAccent else if (ld.day == 1) p.accent else (p.inkSoft and if (inMonth) -1 else 0x66FFFFFF))
            v.setInt(cellId, "setBackgroundColor", if (isToday) p.accent else Color.TRANSPARENT)
        }
        // Ẩn hàng thứ 6 nếu tháng chỉ cần 5 hàng.
        v.setViewVisibility(R.id.row5, if (start + 35 < nextMonth) android.view.View.VISIBLE else android.view.View.GONE)
        v.setOnClickPendingIntent(R.id.root, openApp(ctx))
        return v
    }

    /** Cập nhật mọi widget đang đặt (gọi từ app khi đổi theme). */
    fun refreshAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        mgr.getAppWidgetIds(ComponentName(ctx, TetSmallWidget::class.java)).forEach { mgr.updateAppWidget(it, buildSmall(ctx)) }
        mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java)).forEach { mgr.updateAppWidget(it, buildLarge(ctx)) }
    }
}

/** Widget nhỏ: lịch âm hôm nay + số ngày tới Tết. */
class TetSmallWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { mgr.updateAppWidget(it, TetWidgets.buildSmall(ctx)) }
    }
}

/** Widget lớn: lịch tháng âm dương + số ngày tới Tết. */
class TetLargeWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { mgr.updateAppWidget(it, TetWidgets.buildLarge(ctx)) }
    }
}
