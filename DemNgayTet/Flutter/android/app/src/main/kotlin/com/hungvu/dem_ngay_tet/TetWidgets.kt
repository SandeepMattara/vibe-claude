package com.hungvu.dem_ngay_tet

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.provider.CalendarContract
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.TimeZone

/** Màu widget theo lựa chọn giao diện trong app (key `settings.theme` của shared_preferences). */
data class WidgetPalette(
    val bg: Int, val surface: Int, val ink: Int, val inkSoft: Int, val accent: Int, val onAccent: Int, val bgRes: Int,
    val isDark: Boolean = false,
)

object TetWidgets {
    private val PALETTES = mapOf(
        "light" to WidgetPalette(0xFFFFFBEA.toInt(), 0xFFFFF4CC.toInt(), 0xFF2B1D0A.toInt(), 0xFF6B5A3C.toInt(), 0xFFD98E04.toInt(), 0xFF3A2500.toInt(), R.drawable.widget_bg_light),
        "dark" to WidgetPalette(0xFF0B1424.toInt(), 0xFF14233D.toInt(), 0xFFF4F7FC.toInt(), 0xFFC3CEE0.toInt(), 0xFF4F8DF7.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_dark, isDark = true),
        "pink" to WidgetPalette(0xFFFFF5F8.toInt(), 0xFFFFE4EE.toInt(), 0xFF2A0F1A.toInt(), 0xFF6B3A4E.toInt(), 0xFFE91E63.toInt(), 0xFF1A0610.toInt(), R.drawable.widget_bg_pink),
        "blush" to WidgetPalette(0xFFFFF8FA.toInt(), 0xFFFFEEF3.toInt(), 0xFF2E1A22.toInt(), 0xFF7A5463.toInt(), 0xFFF48FB1.toInt(), 0xFF3B1424.toInt(), R.drawable.widget_bg_blush),
        "red" to WidgetPalette(0xFF1E0708.toInt(), 0xFF3A1013.toInt(), 0xFFFFF5F5.toInt(), 0xFFEBC6C6.toInt(), 0xFFEF5350.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_red, isDark = true),
        "purple" to WidgetPalette(0xFF140B24.toInt(), 0xFF26173F.toInt(), 0xFFF7F3FF.toInt(), 0xFFD3C8EC.toInt(), 0xFF8E5CF7.toInt(), 0xFFFFFFFF.toInt(), R.drawable.widget_bg_purple, isDark = true),
        "green" to WidgetPalette(0xFFF3FBF4.toInt(), 0xFFDFF3E3.toInt(), 0xFF13261A.toInt(), 0xFF3F5B47.toInt(), 0xFF43A047.toInt(), 0xFF0B1F0D.toInt(), R.drawable.widget_bg_green),
        "skyBlue" to WidgetPalette(0xFFEFF8FF.toInt(), 0xFFD6EFFF.toInt(), 0xFF012B45.toInt(), 0xFF2E5F7A.toInt(), 0xFF039BE5.toInt(), 0xFF001B30.toInt(), R.drawable.widget_bg_skyblue),
        "teal" to WidgetPalette(0xFFEDFFFE.toInt(), 0xFFCCFAF7.toInt(), 0xFF001B18.toInt(), 0xFF1D5B56.toInt(), 0xFF00C4B4.toInt(), 0xFF001B18.toInt(), R.drawable.widget_bg_teal),
    )
    private val WEEKDAYS = arrayOf("CHỦ NHẬT", "THỨ HAI", "THỨ BA", "THỨ TƯ", "THỨ NĂM", "THỨ SÁU", "THỨ BẢY")
    private val COUNTDOWN_RES = mapOf(
        "light" to R.drawable.widget_countdown_light,
        "dark" to R.drawable.widget_countdown_dark,
        "pink" to R.drawable.widget_countdown_pink,
        "blush" to R.drawable.widget_countdown_blush,
        "red" to R.drawable.widget_countdown_red,
        "purple" to R.drawable.widget_countdown_purple,
        "green" to R.drawable.widget_countdown_green,
        "skyBlue" to R.drawable.widget_countdown_skyblue,
        "teal" to R.drawable.widget_countdown_teal,
    )

    // Hồ Chí Minh coordinates for weather
    private const val WEATHER_LAT = 10.8231
    private const val WEATHER_LON = 106.6297
    private const val PREF_WEATHER = "widget.weather_cache"
    private const val PREF_WEATHER_TIME = "widget.weather_time"
    private const val PREF_AQI = "widget.aqi_cache"
    private const val PREF_AQI_TIME = "widget.aqi_time"

    fun palette(ctx: Context): WidgetPalette {
        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        var key = prefs.getString("flutter.settings.theme", "system") ?: "system"
        if (key == "system") {
            val night = ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            key = if (night == Configuration.UI_MODE_NIGHT_YES) "dark" else "light"
        }
        return PALETTES[key] ?: PALETTES.getValue("light")
    }

    private fun paletteKey(ctx: Context): String {
        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        var key = prefs.getString("flutter.settings.theme", "system") ?: "system"
        if (key == "system") {
            val night = ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            key = if (night == Configuration.UI_MODE_NIGHT_YES) "dark" else "light"
        }
        return key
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

    /** Đọc sự kiện lịch trên máy cho ngày hôm nay. Trả về tên sự kiện đầu tiên hoặc null. */
    private fun todayFirstEvent(ctx: Context): String? {
        return try {
            val startMs = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh")).also {
                it.set(Calendar.HOUR_OF_DAY, 0); it.set(Calendar.MINUTE, 0); it.set(Calendar.SECOND, 0)
            }.timeInMillis
            val endMs = startMs + 24 * 60 * 60 * 1000L
            val uri = CalendarContract.Events.CONTENT_URI
            val projection = arrayOf(CalendarContract.Events.TITLE, CalendarContract.Events.DTSTART)
            val selection = "${CalendarContract.Events.DTSTART} >= ? AND ${CalendarContract.Events.DTSTART} < ? AND ${CalendarContract.Events.DELETED} = 0"
            val selArgs = arrayOf(startMs.toString(), endMs.toString())
            val cursor = ctx.contentResolver.query(uri, projection, selection, selArgs, CalendarContract.Events.DTSTART)
            cursor?.use {
                if (it.moveToFirst()) it.getString(0)?.trim() else null
            }
        } catch (_: Exception) {
            null
        }
    }

    /** Đếm sự kiện lịch trên máy cho ngày hôm nay. */
    private fun todayEventCount(ctx: Context): Int {
        return try {
            val startMs = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh")).also {
                it.set(Calendar.HOUR_OF_DAY, 0); it.set(Calendar.MINUTE, 0); it.set(Calendar.SECOND, 0)
            }.timeInMillis
            val endMs = startMs + 24 * 60 * 60 * 1000L
            val uri = CalendarContract.Events.CONTENT_URI
            val projection = arrayOf(CalendarContract.Events.TITLE)
            val selection = "${CalendarContract.Events.DTSTART} >= ? AND ${CalendarContract.Events.DTSTART} < ? AND ${CalendarContract.Events.DELETED} = 0"
            val selArgs = arrayOf(startMs.toString(), endMs.toString())
            val cursor = ctx.contentResolver.query(uri, projection, selection, selArgs, null)
            cursor?.use { it.count } ?: 0
        } catch (_: Exception) {
            0
        }
    }

    /** Đọc việc cần làm hôm nay từ Flutter SharedPreferences. */
    private fun todayTasks(ctx: Context): List<String> {
        return try {
            val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val json = prefs.getString("flutter.calendar.tasks", null) ?: return emptyList()
            val arr = org.json.JSONArray(json)
            val cal = Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh"))
            val todayY = cal.get(Calendar.YEAR)
            val todayM = cal.get(Calendar.MONTH) + 1
            val todayD = cal.get(Calendar.DAY_OF_MONTH)
            val titles = mutableListOf<String>()
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val dateStr = obj.optString("date", "")
                // date format: "2026-11-11T00:00:00.000" or "2026-11-11"
                val parts = dateStr.split("T")[0].split("-")
                if (parts.size == 3) {
                    val y = parts[0].toIntOrNull() ?: continue
                    val m = parts[1].toIntOrNull() ?: continue
                    val d = parts[2].toIntOrNull() ?: continue
                    if (y == todayY && m == todayM && d == todayD) {
                        val title = obj.optString("title", "").trim()
                        if (title.isNotEmpty()) titles.add(title)
                    }
                }
            }
            titles
        } catch (_: Exception) {
            emptyList()
        }
    }

    /** Lấy dự báo thời tiết từ Open-Meteo (cache 1 giờ). Trả về string ngắn hoặc null. */
    private fun fetchWeather(ctx: Context): String? {
        val appPrefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val lastTime = appPrefs.getLong(PREF_WEATHER_TIME, 0L)
        val cached = appPrefs.getString(PREF_WEATHER, null)
        if (cached != null && System.currentTimeMillis() - lastTime < 3600_000L) return cached

        return try {
            val url = URL("https://api.open-meteo.com/v1/forecast?latitude=$WEATHER_LAT&longitude=$WEATHER_LON&current=temperature_2m,weathercode&timezone=Asia%2FHo_Chi_Minh")
            val conn = url.openConnection() as HttpURLConnection
            conn.connectTimeout = 5000
            conn.readTimeout = 5000
            val reader = BufferedReader(InputStreamReader(conn.inputStream))
            val json = JSONObject(reader.readText())
            reader.close()
            val current = json.getJSONObject("current")
            val temp = current.getDouble("temperature_2m").toInt()
            val code = current.getInt("weathercode")
            val desc = weatherDesc(code)
            val result = "$desc · $temp°C"
            appPrefs.edit().putString(PREF_WEATHER, result).putLong(PREF_WEATHER_TIME, System.currentTimeMillis()).apply()
            result
        } catch (_: Exception) {
            cached
        }
    }

    /** Lấy chỉ số AQI từ Open-Meteo Air Quality API (cache 1 giờ). */
    private fun fetchAqi(ctx: Context): String? {
        val appPrefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val lastTime = appPrefs.getLong(PREF_AQI_TIME, 0L)
        val cached = appPrefs.getString(PREF_AQI, null)
        if (cached != null && System.currentTimeMillis() - lastTime < 3600_000L) return cached

        return try {
            val url = URL("https://air-quality-api.open-meteo.com/v1/air-quality?latitude=$WEATHER_LAT&longitude=$WEATHER_LON&current=pm2_5,european_aqi&timezone=Asia%2FHo_Chi_Minh")
            val conn = url.openConnection() as HttpURLConnection
            conn.connectTimeout = 5000
            conn.readTimeout = 5000
            val reader = BufferedReader(InputStreamReader(conn.inputStream))
            val json = JSONObject(reader.readText())
            reader.close()
            val current = json.getJSONObject("current")
            val aqi = current.getInt("european_aqi")
            val pm25 = current.getDouble("pm2_5").let { String.format("%.0f", it) }
            val (icon, label) = when {
                aqi <= 20 -> "🟢" to "Rất tốt"
                aqi <= 40 -> "🟡" to "Tốt"
                aqi <= 60 -> "🟠" to "Trung bình"
                aqi <= 80 -> "🔴" to "Kém"
                aqi <= 100 -> "🟣" to "Xấu"
                else -> "⚫" to "Rất xấu"
            }
            val result = "$icon KK $label · PM2.5 ${pm25}µg"
            appPrefs.edit().putString(PREF_AQI, result).putLong(PREF_AQI_TIME, System.currentTimeMillis()).apply()
            result
        } catch (_: Exception) {
            cached
        }
    }

    private fun weatherDesc(code: Int): String = when (code) {
        0 -> "☀️ Nắng"
        1, 2 -> "⛅ Nhiều mây"
        3 -> "☁️ Âm u"
        45, 48 -> "🌫️ Sương mù"
        51, 53, 55 -> "🌦️ Mưa phùn"
        61, 63, 65 -> "🌧️ Mưa"
        71, 73, 75 -> "❄️ Tuyết"
        80, 81, 82 -> "🌦️ Mưa rào"
        95 -> "⛈️ Giông"
        else -> "🌡️ Thời tiết"
    }

    fun buildSmall(ctx: Context): RemoteViews {
        val p = palette(ctx)
        val key = paletteKey(ctx)
        val t = todayVn()
        val d = t[0]; val m = t[1]; val y = t[2]; val wd = t[3]
        val l = LunarCalc.fromSolar(d, m, y)
        val (days, ty) = daysToTet(d, m, y)
        val countdownRes = COUNTDOWN_RES[key] ?: R.drawable.widget_countdown_light
        val rv = RemoteViews(ctx.packageName, R.layout.widget_small).apply {
            setInt(R.id.root, "setBackgroundResource", p.bgRes)
            setViewVisibility(R.id.weekday, View.GONE)
            setTextViewText(R.id.lunar_day, "${l.day}")
            setTextColor(R.id.lunar_day, p.accent)
            setTextViewText(R.id.lunar_month, "tháng ${l.month}${if (l.leap) " nhuận" else ""} · ${LunarCalc.yearCanChi(l.year)}")
            setTextColor(R.id.lunar_month, p.ink)
            setTextViewText(R.id.countdown, countdownText(days, ty))
            setTextColor(R.id.countdown, p.onAccent)
            setInt(R.id.countdown, "setBackgroundResource", countdownRes)
            setOnClickPendingIntent(R.id.root, openApp(ctx))
        }

        // Item 6: event label ở bottom
        try {
            val firstEvent = todayFirstEvent(ctx)
            val eventCount = if (firstEvent != null) todayEventCount(ctx) else 0
            if (firstEvent != null && firstEvent.isNotEmpty()) {
                val eventText = if (eventCount > 1) "📅 $firstEvent +${eventCount - 1}" else "📅 $firstEvent"
                rv.setViewVisibility(R.id.event_label, View.VISIBLE)
                rv.setTextViewText(R.id.event_label, eventText)
                rv.setTextColor(R.id.event_label, p.inkSoft)
            } else {
                rv.setViewVisibility(R.id.event_label, View.GONE)
            }
        } catch (_: Exception) {
            rv.setViewVisibility(R.id.event_label, View.GONE)
        }

        // Việc cần làm hôm nay
        try {
            val tasks = todayTasks(ctx)
            if (tasks.isNotEmpty()) {
                val taskText = if (tasks.size == 1) tasks[0] else "${tasks[0]} +${tasks.size - 1}"
                rv.setViewVisibility(R.id.task_label, View.VISIBLE)
                rv.setTextViewText(R.id.task_label, taskText)
                rv.setTextColor(R.id.task_label, p.accent)
            } else {
                rv.setViewVisibility(R.id.task_label, View.GONE)
            }
        } catch (_: Exception) {
            rv.setViewVisibility(R.id.task_label, View.GONE)
        }

        // Item 7: weather + AQI fetch (song song)
        Thread {
            val weather = fetchWeather(ctx)
            val aqi = fetchAqi(ctx)
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, TetSmallWidget::class.java))
            if (ids.isNotEmpty()) {
                val update = RemoteViews(ctx.packageName, R.layout.widget_small)
                if (weather != null) {
                    update.setViewVisibility(R.id.weather_label, View.VISIBLE)
                    update.setTextViewText(R.id.weather_label, weather)
                    update.setTextColor(R.id.weather_label, p.inkSoft)
                } else {
                    update.setViewVisibility(R.id.weather_label, View.GONE)
                }
                if (aqi != null) {
                    update.setViewVisibility(R.id.aqi_label, View.VISIBLE)
                    update.setTextViewText(R.id.aqi_label, aqi)
                    update.setTextColor(R.id.aqi_label, p.inkSoft)
                } else {
                    update.setViewVisibility(R.id.aqi_label, View.GONE)
                }
                ids.forEach { mgr.partiallyUpdateAppWidget(it, update) }
            }
        }.start()

        return rv
    }

    fun buildLarge(ctx: Context): RemoteViews {
        val p = palette(ctx)
        val key = paletteKey(ctx)
        val t = todayVn()
        val d = t[0]; val m = t[1]; val y = t[2]
        val l = LunarCalc.fromSolar(d, m, y)
        val (days, ty) = daysToTet(d, m, y)
        val countdownRes = COUNTDOWN_RES[key] ?: R.drawable.widget_countdown_light
        val v = RemoteViews(ctx.packageName, R.layout.widget_large)
        v.setInt(R.id.root, "setBackgroundResource", p.bgRes)
        v.setTextViewText(R.id.title, "Tháng $m, $y")
        v.setTextColor(R.id.title, p.ink)
        val todayJd = LunarCalc.jd(d, m, y)
        v.setTextViewText(R.id.lunar_info,
            "${l.day}/${l.month}${if (l.leap) " nhuận" else ""} · năm ${LunarCalc.yearCanChi(l.year)}")
        v.setTextColor(R.id.lunar_info, p.inkSoft)
        v.setTextViewText(R.id.countdown, if (days == 0) "Chúc mừng\nnăm mới!" else "Còn $days ngày\ntới Tết")
        v.setTextColor(R.id.countdown, p.onAccent)
        v.setInt(R.id.countdown_wrapper, "setBackgroundResource", countdownRes)
        for (i in 0 until 7) v.setTextColor(ctx.resources.getIdentifier("wh$i", "id", ctx.packageName), if (i == 6) p.accent else p.inkSoft)

        // Việc cần làm hôm nay (top-left, dòng thứ 3)
        val todayTasks = todayTasks(ctx)
        if (todayTasks.isNotEmpty()) {
            val taskText = if (todayTasks.size == 1) todayTasks[0] else "${todayTasks[0]} +${todayTasks.size - 1}"
            v.setViewVisibility(R.id.task_label, View.VISIBLE)
            v.setTextViewText(R.id.task_label, taskText)
            v.setTextColor(R.id.task_label, p.accent)
        } else {
            v.setViewVisibility(R.id.task_label, View.GONE)
        }

        // Lưới 6×7 bắt đầu từ thứ Hai.
        val first = LunarCalc.jd(1, m, y)
        val offset = (first + 1) % 7 // jd%7: 0=T2 ... 6=CN
        val start = first - offset
        val nextMonth = if (m == 12) LunarCalc.jd(1, 1, y + 1) else LunarCalc.jd(1, m + 1, y)
        // Item 3: chọn drawable cho ô hôm nay theo theme
        val todayCellRes = if (p.isDark) R.drawable.widget_cell_today_dark else R.drawable.widget_cell_today
        var todayCellIndex = -1
        for (i in 0 until 42) {
            val jd = start + i
            val (sd, sm, sy) = LunarCalc.fromJd(jd)
            val ld = LunarCalc.fromSolar(sd, sm, sy)
            val inMonth = jd in first until nextMonth
            val sdId = ctx.resources.getIdentifier("sd$i", "id", ctx.packageName)
            val ldId = ctx.resources.getIdentifier("ld$i", "id", ctx.packageName)
            val cellId = ctx.resources.getIdentifier("cell$i", "id", ctx.packageName)
            v.setTextViewText(sdId, "$sd")
            val isToday = jd == todayJd
            if (isToday) todayCellIndex = i
            val ldText = if (ld.day == 1) "${ld.day}/${ld.month}" else "${ld.day}"
            // Thêm chấm tròn ● nếu hôm nay có việc cần làm
            v.setTextViewText(ldId, if (isToday && todayTasks.isNotEmpty()) "● $ldText" else ldText)
            val sunday = i % 7 == 6
            val main = when { isToday -> p.onAccent; !inMonth -> p.inkSoft and 0x66FFFFFF; sunday -> p.accent; else -> p.ink }
            v.setTextColor(sdId, main)
            v.setTextColor(ldId, if (isToday) p.onAccent else if (ld.day == 1) p.accent else (p.inkSoft and if (inMonth) -1 else 0x66FFFFFF))
            // Item 3: dùng drawable có border cho ô hôm nay
            if (isToday) {
                v.setInt(cellId, "setBackgroundResource", todayCellRes)
            } else {
                v.setInt(cellId, "setBackgroundColor", Color.TRANSPARENT)
            }
        }
        // Ẩn hàng thứ 6 nếu tháng chỉ cần 5 hàng.
        v.setViewVisibility(R.id.row5, if (start + 35 < nextMonth) android.view.View.VISIBLE else android.view.View.GONE)
        v.setOnClickPendingIntent(R.id.root, openApp(ctx))

        // Weather + AQI cho large widget
        Thread {
            val weather = fetchWeather(ctx)
            val aqi = fetchAqi(ctx)
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java))
            if (ids.isNotEmpty()) {
                val update = RemoteViews(ctx.packageName, R.layout.widget_large)
                if (weather != null) {
                    update.setViewVisibility(R.id.weather_label, View.VISIBLE)
                    update.setTextViewText(R.id.weather_label, weather)
                    update.setTextColor(R.id.weather_label, p.inkSoft)
                } else {
                    update.setViewVisibility(R.id.weather_label, View.GONE)
                }
                if (aqi != null) {
                    update.setViewVisibility(R.id.aqi_label, View.VISIBLE)
                    update.setTextViewText(R.id.aqi_label, aqi)
                    update.setTextColor(R.id.aqi_label, p.inkSoft)
                } else {
                    update.setViewVisibility(R.id.aqi_label, View.GONE)
                }
                ids.forEach { mgr.partiallyUpdateAppWidget(it, update) }
            }
        }.start()

        return v
    }

    /** Cập nhật mọi widget đang đặt (gọi từ app khi đổi theme). */
    fun refreshAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        mgr.getAppWidgetIds(ComponentName(ctx, TetSmallWidget::class.java)).forEach { mgr.updateAppWidget(it, buildSmall(ctx)) }
        mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java)).forEach { mgr.updateAppWidget(it, buildLarge(ctx)) }
    }
}

/** Widget nhỏ: lịch âm hôm nay + số ngày tới Tết + sự kiện + thời tiết. */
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
