package com.hdc.saptet

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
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
    private const val PREF_FORECAST = "widget.forecast_cache"
    private const val PREF_LARGE_OFFSET = "large.month_offset"
    private const val PREF_LARGE_SELECTED = "large.selected"
    private const val PREF_CAL_TYPE = "widget.cal_type"
    const val ACTION_PREV = "com.hdc.saptet.widget.PREV"
    const val ACTION_NEXT = "com.hdc.saptet.widget.NEXT"
    const val ACTION_TODAY = "com.hdc.saptet.widget.TODAY"
    const val ACTION_SELECT = "com.hdc.saptet.widget.SELECT"
    const val ACTION_CAL_PREV = "com.hdc.saptet.widget.CAL_PREV"
    const val ACTION_CAL_NEXT = "com.hdc.saptet.widget.CAL_NEXT"
    const val EXTRA_DAY = "day"
    private const val PREF_FORECAST_TIME = "widget.forecast_time"

    private val CAL_NAMES = arrayOf("Công việc", "Gia đình", "Công Giáo", "Phật giáo")
    private val CAL_ACCENT_LIGHT = intArrayOf(0xFF1565C0.toInt(), 0xFFE65100.toInt(), 0xFF7B1FA2.toInt(), 0xFFF57F17.toInt())
    private val CAL_ACCENT_DARK  = intArrayOf(0xFF42A5F5.toInt(), 0xFFFF8A65.toInt(), 0xFFFF6D00.toInt(), 0xFFFFCA28.toInt())

    private fun calType(ctx: Context): Int {
        return ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE).getInt(PREF_CAL_TYPE, 0)
    }

    private fun calAccent(ctx: Context, isDark: Boolean): Int {
        val t = calType(ctx)
        return if (isDark) CAL_ACCENT_DARK[t] else CAL_ACCENT_LIGHT[t]
    }

    /** Parse flutter.calendar.*_events JSON → Set<yyyymmdd int> for given month. */
    private fun calEventDaysInMonth(ctx: Context, type: Int, year: Int, month: Int): Set<Int> {
        if (type == 0) return emptySet() // work: use device calendar
        val key = when (type) {
            1 -> "flutter.calendar.family_events"
            2 -> "flutter.calendar.catholic_events"
            3 -> "flutter.calendar.buddhist_events"
            else -> return emptySet()
        }
        return try {
            val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val json = prefs.getString(key, null) ?: return emptySet()
            val arr = org.json.JSONArray(json)
            val out = mutableSetOf<Int>()
            for (i in 0 until arr.length()) {
                val dayStr = arr.getJSONObject(i).optString("day", "")
                if (dayStr.length == 8) {
                    val y = dayStr.substring(0, 4).toIntOrNull() ?: continue
                    val m = dayStr.substring(4, 6).toIntOrNull() ?: continue
                    val d = dayStr.substring(6, 8).toIntOrNull() ?: continue
                    if (y == year && m == month) out.add(dayKey(y, m, d))
                }
            }
            out
        } catch (_: Exception) {
            emptySet()
        }
    }

    /** Same as calEventDaysInMonth but for a 42-cell grid range (may span 3 months). */
    private fun calEventDaysInRange(ctx: Context, type: Int, startJd: Int, count: Int): Set<Int> {
        if (type == 0) return emptySet()
        val key = when (type) {
            1 -> "flutter.calendar.family_events"
            2 -> "flutter.calendar.catholic_events"
            3 -> "flutter.calendar.buddhist_events"
            else -> return emptySet()
        }
        return try {
            val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val json = prefs.getString(key, null) ?: return emptySet()
            val arr = org.json.JSONArray(json)
            val out = mutableSetOf<Int>()
            for (i in 0 until arr.length()) {
                val dayStr = arr.getJSONObject(i).optString("day", "")
                if (dayStr.length == 8) {
                    val y = dayStr.substring(0, 4).toIntOrNull() ?: continue
                    val m = dayStr.substring(4, 6).toIntOrNull() ?: continue
                    val d = dayStr.substring(6, 8).toIntOrNull() ?: continue
                    out.add(dayKey(y, m, d))
                }
            }
            out
        } catch (_: Exception) {
            emptySet()
        }
    }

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

    private fun smallAction(ctx: Context, action: String, req: Int): PendingIntent {
        val i = Intent(ctx, TetSmallWidget::class.java).setAction(action)
        return PendingIntent.getBroadcast(ctx, req, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun openApp(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(ctx, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private const val DAY_MS = 24 * 60 * 60 * 1000L
    private val TZ_VN = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")
    private val TZ_UTC = TimeZone.getTimeZone("UTC")

    /** Khoá ngày dạng yyyymmdd. */
    private fun dayKey(y: Int, m: Int, d: Int) = y * 10000 + m * 100 + d

    private data class DevEvent(val title: String, val allDay: Boolean, val begin: Long, val days: Set<Int>)

    /** Lịch đã chọn trong app: null = chưa kết nối, rỗng = chưa bật lịch nào. */
    private fun calendarFilter(ctx: Context): Set<String>? {
        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.calendar.widget_ids", null) ?: return null
        return raw.split(',').filter { it.isNotBlank() }.toSet()
    }

    /**
     * Sự kiện trên máy trong khoảng [fromMs, toMs), theo lịch đã chọn trong app.
     * Đọc bảng Instances (không phải Events) để có cả các lần lặp của sự kiện định kỳ.
     */
    private fun deviceEvents(ctx: Context, fromMs: Long, toMs: Long): List<DevEvent> {
        val filter = calendarFilter(ctx) ?: return emptyList()
        if (filter.isEmpty()) return emptyList()
        if (ctx.checkSelfPermission(android.Manifest.permission.READ_CALENDAR) != PackageManager.PERMISSION_GRANTED) return emptyList()
        return try {
            val uri = CalendarContract.Instances.CONTENT_URI.buildUpon().also {
                ContentUris.appendId(it, fromMs - DAY_MS)
                ContentUris.appendId(it, toMs + DAY_MS)
            }.build()
            val proj = arrayOf(
                CalendarContract.Instances.TITLE, CalendarContract.Instances.BEGIN, CalendarContract.Instances.END,
                CalendarContract.Instances.ALL_DAY, CalendarContract.Instances.CALENDAR_ID,
            )
            val out = mutableListOf<DevEvent>()
            ctx.contentResolver.query(uri, proj, null, null, CalendarContract.Instances.BEGIN)?.use { c ->
                while (c.moveToNext()) {
                    if (c.getLong(4).toString() !in filter) continue
                    val title = c.getString(0)?.trim().orEmpty()
                    if (title.isEmpty()) continue
                    val begin = c.getLong(1)
                    val allDay = c.getInt(3) == 1
                    var end = c.getLong(2)
                    if (end <= begin) end = begin + if (allDay) DAY_MS else 1
                    // Sự kiện cả ngày lưu mốc 00:00 UTC → tính ngày theo UTC, còn lại theo giờ VN.
                    val cal = Calendar.getInstance(if (allDay) TZ_UTC else TZ_VN).apply {
                        timeInMillis = begin
                        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                    }
                    val days = mutableSetOf<Int>()
                    while (cal.timeInMillis < end && days.size < 62) {
                        days.add(dayKey(cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH)))
                        cal.add(Calendar.DAY_OF_MONTH, 1)
                    }
                    out.add(DevEvent(title, allDay, begin, days))
                }
            }
            out
        } catch (_: Exception) {
            emptyList()
        }
    }

    /** Mốc 00:00 giờ VN của ngày d/m/y. */
    private fun vnMidnight(d: Int, m: Int, y: Int): Long =
        Calendar.getInstance(TZ_VN).apply { clear(); set(y, m - 1, d) }.timeInMillis

    /** Dòng "📅 Tên sự kiện +n" cho hôm nay; null nếu không có. */
    private fun todayEventText(ctx: Context, d: Int, m: Int, y: Int): String? {
        val from = vnMidnight(d, m, y)
        val key = dayKey(y, m, d)
        val today = deviceEvents(ctx, from, from + DAY_MS)
            .filter { key in it.days }
            .sortedWith(compareBy<DevEvent>({ !it.allDay }, { it.begin }))
        if (today.isEmpty()) return null
        return if (today.size > 1) "📅 ${today[0].title} +${today.size - 1}" else "📅 ${today[0].title}"
    }

    /** Việc cần làm theo ngày (yyyymmdd → tiêu đề). */
    private fun tasksByDay(ctx: Context): Map<Int, List<String>> {
        return try {
            val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val json = prefs.getString("flutter.calendar.tasks", null) ?: return emptyMap()
            val arr = org.json.JSONArray(json)
            val out = mutableMapOf<Int, MutableList<String>>()
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                val parts = o.optString("date", "").split("T")[0].split("-")
                if (parts.size != 3) continue
                val y = parts[0].toIntOrNull() ?: continue
                val m = parts[1].toIntOrNull() ?: continue
                val d = parts[2].toIntOrNull() ?: continue
                val title = o.optString("title", "").trim()
                out.getOrPut(dayKey(y, m, d)) { mutableListOf() }.apply { if (title.isNotEmpty()) add(title) }
            }
            out
        } catch (_: Exception) {
            emptyMap()
        }
    }

    /** Dự báo 16 ngày (yyyymmdd → emoji) từ cache; [fetchForecast] làm mới cache. */
    private fun cachedForecast(ctx: Context): Map<Int, String> {
        val raw = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE).getString(PREF_FORECAST, null) ?: return emptyMap()
        return try {
            val o = JSONObject(raw)
            o.keys().asSequence().associate { it.toInt() to o.getString(it) }
        } catch (_: Exception) {
            emptyMap()
        }
    }

    /** Tải dự báo theo ngày (cache 3 giờ). Trả true nếu cache vừa đổi. */
    private fun fetchForecast(ctx: Context): Boolean {
        val prefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val c = coords(ctx)
        val tag = coordTag(c)
        val sameLoc = prefs.getString(PREF_FORECAST + "_loc", null) == tag
        if (sameLoc && System.currentTimeMillis() - prefs.getLong(PREF_FORECAST_TIME, 0L) < 3 * 3600_000L) return false
        return try {
            val url = URL("https://api.open-meteo.com/v1/forecast?latitude=${c.first}&longitude=${c.second}&daily=weathercode&forecast_days=16&timezone=Asia%2FHo_Chi_Minh")
            val conn = url.openConnection() as HttpURLConnection
            conn.connectTimeout = 5000
            conn.readTimeout = 5000
            val json = conn.inputStream.bufferedReader().use { JSONObject(it.readText()) }
            val daily = json.getJSONObject("daily")
            val dates = daily.getJSONArray("time")
            val codes = daily.getJSONArray("weathercode")
            val out = JSONObject()
            for (i in 0 until dates.length()) {
                val k = dates.getString(i).replace("-", "")
                out.put(k, weatherDesc(codes.getInt(i)).substringBefore(' '))
            }
            val old = prefs.getString(PREF_FORECAST, null)
            prefs.edit().putString(PREF_FORECAST, out.toString()).putString(PREF_FORECAST + "_loc", tag).putLong(PREF_FORECAST_TIME, System.currentTimeMillis()).apply()
            old != out.toString()
        } catch (_: Exception) {
            false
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

    /**
     * Toạ độ cho thời tiết: vị trí cuối cùng máy biết (nếu đã cấp quyền), rồi tới toạ độ
     * app đã lưu (`weather.lat/lon`), cuối cùng là TP.HCM.
     */
    private fun coords(ctx: Context): Pair<Double, Double> {
        try {
            if (ctx.checkSelfPermission(android.Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
                val lm = ctx.getSystemService(Context.LOCATION_SERVICE) as android.location.LocationManager
                val best = lm.getProviders(true).mapNotNull { lm.getLastKnownLocation(it) }.maxByOrNull { it.time }
                if (best != null) return best.latitude to best.longitude
            }
        } catch (_: Exception) {}
        val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val lat = prefs.getString("flutter.weather.lat", null)?.toDoubleOrNull() ?: WEATHER_LAT
        val lon = prefs.getString("flutter.weather.lon", null)?.toDoubleOrNull() ?: WEATHER_LON
        return lat to lon
    }

    /** Nhãn toạ độ (làm tròn ~1 km) để biết cache thời tiết có còn đúng nơi không. */
    private fun coordTag(c: Pair<Double, Double>) = String.format(java.util.Locale.US, "%.2f,%.2f", c.first, c.second)

    /** Lấy dự báo thời tiết từ Open-Meteo (cache 1 giờ). Trả về string ngắn hoặc null. */
    private fun fetchWeather(ctx: Context): String? {
        val appPrefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val lastTime = appPrefs.getLong(PREF_WEATHER_TIME, 0L)
        val cached = appPrefs.getString(PREF_WEATHER, null)
        val c = coords(ctx)
        val tag = coordTag(c)
        val sameLoc = appPrefs.getString(PREF_WEATHER + "_loc", null) == tag
        if (cached != null && sameLoc && System.currentTimeMillis() - lastTime < 3600_000L) return cached

        return try {
            val url = URL("https://api.open-meteo.com/v1/forecast?latitude=${c.first}&longitude=${c.second}&current=temperature_2m,weathercode&timezone=Asia%2FHo_Chi_Minh")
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
            appPrefs.edit().putString(PREF_WEATHER, result).putString(PREF_WEATHER + "_loc", tag).putLong(PREF_WEATHER_TIME, System.currentTimeMillis()).apply()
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
        val c = coords(ctx)
        val tag = coordTag(c)
        val sameLoc = appPrefs.getString(PREF_AQI + "_loc", null) == tag
        if (cached != null && sameLoc && System.currentTimeMillis() - lastTime < 3600_000L) return cached

        return try {
            val url = URL("https://air-quality-api.open-meteo.com/v1/air-quality?latitude=${c.first}&longitude=${c.second}&current=pm2_5,european_aqi&timezone=Asia%2FHo_Chi_Minh")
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
            appPrefs.edit().putString(PREF_AQI, result).putString(PREF_AQI + "_loc", tag).putLong(PREF_AQI_TIME, System.currentTimeMillis()).apply()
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
        val calT = calType(ctx)
        val calColor = calAccent(ctx, p.isDark)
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
            // Calendar type switcher: ‹ prev  |  label→next  |  next ›
            setTextViewText(R.id.cal_label, CAL_NAMES[calT])
            setTextColor(R.id.cal_label, calColor)
            setTextColor(R.id.cal_prev, calColor)
            setTextColor(R.id.cal_next, calColor)
            setOnClickPendingIntent(R.id.cal_prev, smallAction(ctx, ACTION_CAL_PREV, 10))
            setOnClickPendingIntent(R.id.cal_next, smallAction(ctx, ACTION_CAL_NEXT, 11))
            setOnClickPendingIntent(R.id.cal_label, smallAction(ctx, ACTION_CAL_NEXT, 12))
        }

        // Sự kiện hôm nay từ lịch trên máy (theo lịch đã chọn trong app)
        val eventText = todayEventText(ctx, d, m, y)
        if (eventText != null) {
            rv.setViewVisibility(R.id.event_label, View.VISIBLE)
            rv.setTextViewText(R.id.event_label, eventText)
            rv.setTextColor(R.id.event_label, p.inkSoft)
        } else {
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

    private fun largeAction(ctx: Context, action: String, req: Int, day: Int = 0): PendingIntent {
        val i = Intent(ctx, TetLargeWidget::class.java).setAction(action).putExtra(EXTRA_DAY, day)
        return PendingIntent.getBroadcast(ctx, req, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Bấm mũi tên / tiêu đề / một ngày trên widget lớn. */
    fun onLargeAction(ctx: Context, action: String, day: Int) {
        val prefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val off = prefs.getInt(PREF_LARGE_OFFSET, 0)
        val curCalT = prefs.getInt(PREF_CAL_TYPE, 0)
        val e = prefs.edit()
        when (action) {
            ACTION_PREV -> e.putInt(PREF_LARGE_OFFSET, off - 1).putInt(PREF_LARGE_SELECTED, 0)
            ACTION_NEXT -> e.putInt(PREF_LARGE_OFFSET, off + 1).putInt(PREF_LARGE_SELECTED, 0)
            ACTION_TODAY -> e.putInt(PREF_LARGE_OFFSET, 0).putInt(PREF_LARGE_SELECTED, 0)
            ACTION_SELECT -> {
                // Bấm ngày của tháng kề bên (ô mờ) thì chuyển luôn sang tháng đó.
                val t = todayVn()
                val months = (day / 10000 - t[2]) * 12 + (day / 100 % 100 - t[1])
                e.putInt(PREF_LARGE_OFFSET, months).putInt(PREF_LARGE_SELECTED, day)
            }
            ACTION_CAL_PREV -> e.putInt(PREF_CAL_TYPE, (curCalT - 1 + CAL_NAMES.size) % CAL_NAMES.size)
            ACTION_CAL_NEXT -> e.putInt(PREF_CAL_TYPE, (curCalT + 1) % CAL_NAMES.size)
        }
        e.commit()
        val mgr = AppWidgetManager.getInstance(ctx)
        mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java)).forEach { mgr.updateAppWidget(it, buildLarge(ctx)) }
        // Also refresh small widgets when cal type changes
        if (action == ACTION_CAL_PREV || action == ACTION_CAL_NEXT) {
            mgr.getAppWidgetIds(ComponentName(ctx, TetSmallWidget::class.java)).forEach { mgr.updateAppWidget(it, buildSmall(ctx)) }
        }
    }

    /** Xử lý action từ widget nhỏ (chuyển loại lịch). */
    fun onSmallAction(ctx: Context, action: String) {
        val prefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val curCalT = prefs.getInt(PREF_CAL_TYPE, 0)
        when (action) {
            ACTION_CAL_PREV -> prefs.edit().putInt(PREF_CAL_TYPE, (curCalT - 1 + CAL_NAMES.size) % CAL_NAMES.size).commit()
            ACTION_CAL_NEXT -> prefs.edit().putInt(PREF_CAL_TYPE, (curCalT + 1) % CAL_NAMES.size).commit()
        }
        val mgr = AppWidgetManager.getInstance(ctx)
        mgr.getAppWidgetIds(ComponentName(ctx, TetSmallWidget::class.java)).forEach { mgr.updateAppWidget(it, buildSmall(ctx)) }
        mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java)).forEach { mgr.updateAppWidget(it, buildLarge(ctx)) }
    }

    fun buildLarge(ctx: Context): RemoteViews {
        val p = palette(ctx)
        val key = paletteKey(ctx)
        val calT = calType(ctx)
        val calColor = calAccent(ctx, p.isDark)
        val t = todayVn()
        val d = t[0]; val m = t[1]; val y = t[2]
        val l = LunarCalc.fromSolar(d, m, y)
        val (days, ty) = daysToTet(d, m, y)
        val countdownRes = COUNTDOWN_RES[key] ?: R.drawable.widget_countdown_light
        val v = RemoteViews(ctx.packageName, R.layout.widget_large)
        // Widget tháng nền trong hơn widget nhỏ (75% thay vì 85%): bộ drawable widget_bg_large_*.
        val largeBg = ctx.resources.getIdentifier(
            ctx.resources.getResourceEntryName(p.bgRes).replace("widget_bg_", "widget_bg_large_"), "drawable", ctx.packageName,
        ).takeIf { it != 0 } ?: p.bgRes
        v.setInt(R.id.root, "setBackgroundResource", largeBg)
        // Tháng đang xem = tháng hiện tại + offset (bấm ‹ ›); ngày chọn mặc định là hôm nay.
        val wprefs = ctx.getSharedPreferences("TetWidgetPrefs", Context.MODE_PRIVATE)
        val viewOffset = wprefs.getInt(PREF_LARGE_OFFSET, 0)
        val vm0 = (y * 12 + (m - 1)) + viewOffset
        val vy = vm0 / 12
        val vm = vm0 % 12 + 1
        val todayKey = dayKey(y, m, d)
        val selectedKey = wprefs.getInt(PREF_LARGE_SELECTED, 0).takeIf { it != 0 } ?: if (viewOffset == 0) todayKey else 0
        v.setTextViewText(R.id.title, "Tháng $vm, $vy")
        v.setTextColor(R.id.title, p.ink)
        v.setTextColor(R.id.prev, p.accent)
        v.setTextColor(R.id.next, p.accent)
        v.setOnClickPendingIntent(R.id.prev, largeAction(ctx, ACTION_PREV, 1))
        v.setOnClickPendingIntent(R.id.next, largeAction(ctx, ACTION_NEXT, 2))
        v.setOnClickPendingIntent(R.id.title, largeAction(ctx, ACTION_TODAY, 3))
        // Calendar type switcher: ‹ prev  |  label→next  |  next ›
        v.setTextViewText(R.id.cal_label, CAL_NAMES[calT])
        v.setTextColor(R.id.cal_label, calColor)
        v.setTextColor(R.id.cal_prev, calColor)
        v.setTextColor(R.id.cal_next, calColor)
        v.setOnClickPendingIntent(R.id.cal_prev, largeAction(ctx, ACTION_CAL_PREV, 7))
        v.setOnClickPendingIntent(R.id.cal_next, largeAction(ctx, ACTION_CAL_NEXT, 8))
        v.setOnClickPendingIntent(R.id.cal_label, largeAction(ctx, ACTION_CAL_NEXT, 9))
        val todayJd = LunarCalc.jd(d, m, y)
        v.setTextViewText(R.id.lunar_info,
            "${l.day}/${l.month}${if (l.leap) " nhuận" else ""} · năm ${LunarCalc.yearCanChi(l.year)}")
        v.setTextColor(R.id.lunar_info, p.inkSoft)
        v.setTextViewText(R.id.countdown, if (days == 0) "Chúc mừng\nnăm mới!" else "Còn $days ngày\ntới Tết")
        v.setTextColor(R.id.countdown, p.onAccent)
        v.setInt(R.id.countdown_wrapper, "setBackgroundResource", countdownRes)
        for (i in 0 until 7) v.setTextColor(ctx.resources.getIdentifier("wh$i", "id", ctx.packageName), if (i == 6) p.accent else p.inkSoft)

        // Lưới 6×7 bắt đầu từ thứ Hai.
        val first = LunarCalc.jd(1, vm, vy)
        val offset = (first + 1) % 7 // jd%7: 0=T2 ... 6=CN
        val start = first - offset
        val nextMonth = if (vm == 12) LunarCalc.jd(1, 1, vy + 1) else LunarCalc.jd(1, vm + 1, vy)
        // Item 3: chọn drawable cho ô hôm nay theo theme
        val todayCellRes = if (p.isDark) R.drawable.widget_cell_today_dark else R.drawable.widget_cell_today
        var todayCellIndex = -1
        // Ngày có sự kiện / việc cần làm → chấm; dự báo thời tiết → icon (giống lưới trong app).
        val (fd, fm, fy) = LunarCalc.fromJd(start)
        val gridFrom = vnMidnight(fd, fm, fy)
        val gridEvents = if (calT == 0) deviceEvents(ctx, gridFrom, gridFrom + 42 * DAY_MS) else emptyList()
        val tasksMap = if (calT == 0) tasksByDay(ctx) else emptyMap()
        val calSourceDays = if (calT > 0) calEventDaysInRange(ctx, calT, start, 42) else emptySet()
        val markedDays = tasksMap.keys + gridEvents.flatMap { it.days } + calSourceDays
        val forecast = cachedForecast(ctx)
        for (i in 0 until 42) {
            val jd = start + i
            val (sd, sm, sy) = LunarCalc.fromJd(jd)
            val ld = LunarCalc.fromSolar(sd, sm, sy)
            val inMonth = jd in first until nextMonth
            val sdId = ctx.resources.getIdentifier("sd$i", "id", ctx.packageName)
            val ldId = ctx.resources.getIdentifier("ld$i", "id", ctx.packageName)
            val cellId = ctx.resources.getIdentifier("cell$i", "id", ctx.packageName)
            v.setTextViewText(sdId, "$sd")
            val dk = dayKey(sy, sm, sd)
            val isToday = jd == todayJd
            val isSel = dk == selectedKey
            if (isToday) todayCellIndex = i
            v.setOnClickPendingIntent(cellId, largeAction(ctx, ACTION_SELECT, 100 + i, dk))
            val ldText = if (ld.day == 1) "${ld.day}/${ld.month}" else "${ld.day}"
            // Thêm chấm tròn ● nếu hôm nay có việc cần làm
            v.setTextViewText(ldId, ldText)
            val mark = (forecast[dk].orEmpty()) + (if (dk in markedDays) "●" else "")
            val dtId = ctx.resources.getIdentifier("dt$i", "id", ctx.packageName)
            // INVISIBLE (không GONE) để ô có/không chấm vẫn cao bằng nhau, số không lệch hàng.
            v.setViewVisibility(dtId, if (mark.isEmpty()) View.INVISIBLE else View.VISIBLE)
            v.setTextViewText(dtId, mark)
            v.setTextColor(dtId, if (isSel) p.onAccent else p.accent)
            val sunday = i % 7 == 6
            // Ô đang chọn tô nền; hôm nay (khi không được chọn) nổi bằng màu nhấn.
            val main = when { isSel -> p.onAccent; isToday -> p.accent; !inMonth -> p.inkSoft and 0x66FFFFFF; sunday -> p.accent; else -> p.ink }
            v.setTextColor(sdId, main)
            v.setTextColor(ldId, if (isSel) p.onAccent else if (ld.day == 1 || isToday) p.accent else (p.inkSoft and if (inMonth) -1 else 0x66FFFFFF))
            if (isSel) {
                v.setInt(cellId, "setBackgroundResource", todayCellRes)
                // Drawable gốc màu cam cố định → nhuộm theo màu nhấn của theme.
                if (android.os.Build.VERSION.SDK_INT >= 31) {
                    v.setColorStateList(cellId, "setBackgroundTintList", android.content.res.ColorStateList.valueOf(p.accent))
                }
            } else {
                v.setInt(cellId, "setBackgroundColor", Color.TRANSPARENT)
            }
        }
        // Sự kiện của ngày đang chọn: chỉ tiêu đề, mỗi sự kiện một dòng, tối đa 2 dòng
        if (selectedKey != 0) {
            val selTitles: List<String> = if (calT == 0) {
                (gridEvents.filter { selectedKey in it.days }.sortedWith(compareBy<DevEvent>({ !it.allDay }, { it.begin })).map { it.title } +
                    tasksMap[selectedKey].orEmpty()).distinct()
            } else {
                // For non-work calendars, look up events from flutter prefs for selected day
                val selKey = when (calT) {
                    1 -> "flutter.calendar.family_events"
                    2 -> "flutter.calendar.catholic_events"
                    3 -> "flutter.calendar.buddhist_events"
                    else -> ""
                }
                try {
                    val prefs = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    val json = prefs.getString(selKey, null)
                    if (json != null) {
                        val arr = org.json.JSONArray(json)
                        val list = mutableListOf<String>()
                        for (i in 0 until arr.length()) {
                            val o = arr.getJSONObject(i)
                            val dayStr = o.optString("day", "")
                            if (dayStr.length == 8) {
                                val y2 = dayStr.substring(0, 4).toIntOrNull() ?: continue
                                val m2 = dayStr.substring(4, 6).toIntOrNull() ?: continue
                                val d2 = dayStr.substring(6, 8).toIntOrNull() ?: continue
                                if (dayKey(y2, m2, d2) == selectedKey) {
                                    val title = o.optString("title", "").trim()
                                    if (title.isNotEmpty()) list.add(title)
                                }
                            }
                        }
                        list
                    } else emptyList()
                } catch (_: Exception) { emptyList() }
            }
            val date = "${selectedKey % 100}/${selectedKey / 100 % 100}"
            val text = when {
                selTitles.isEmpty() -> "$date · Không có sự kiện"
                selTitles.size == 1 -> "$date · ${selTitles[0]}"
                selTitles.size == 2 -> "$date · ${selTitles[0]}\n${selTitles[1]}"
                else -> "$date · ${selTitles[0]}\n${selTitles[1]} +${selTitles.size - 2}"
            }
            v.setViewVisibility(R.id.sel_events, View.VISIBLE)
            v.setTextViewText(R.id.sel_events, text)
            v.setTextColor(R.id.sel_events, if (selTitles.isEmpty()) p.inkSoft else calColor)
        } else {
            v.setViewVisibility(R.id.sel_events, View.GONE)
        }
        // Ẩn hàng thứ 6 nếu tháng chỉ cần 5 hàng.
        v.setViewVisibility(R.id.row5, if (start + 35 < nextMonth) android.view.View.VISIBLE else android.view.View.GONE)
        v.setOnClickPendingIntent(R.id.root, openApp(ctx))

        // Weather + AQI cho large widget
        Thread {
            // Dự báo theo ngày vừa đổi → vẽ lại cả widget để icon trong lưới cập nhật.
            if (fetchForecast(ctx)) {
                val mgr = AppWidgetManager.getInstance(ctx)
                mgr.getAppWidgetIds(ComponentName(ctx, TetLargeWidget::class.java)).forEach { mgr.updateAppWidget(it, buildLarge(ctx)) }
                return@Thread
            }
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

    override fun onReceive(ctx: Context, intent: Intent) {
        when (val a = intent.action) {
            TetWidgets.ACTION_CAL_PREV, TetWidgets.ACTION_CAL_NEXT -> TetWidgets.onSmallAction(ctx, a)
            else -> super.onReceive(ctx, intent)
        }
    }
}

/** Widget lớn: lịch tháng âm dương + số ngày tới Tết. */
class TetLargeWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { mgr.updateAppWidget(it, TetWidgets.buildLarge(ctx)) }
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        when (val a = intent.action) {
            TetWidgets.ACTION_PREV, TetWidgets.ACTION_NEXT, TetWidgets.ACTION_TODAY, TetWidgets.ACTION_SELECT,
            TetWidgets.ACTION_CAL_PREV, TetWidgets.ACTION_CAL_NEXT ->
                TetWidgets.onLargeAction(ctx, a, intent.getIntExtra(TetWidgets.EXTRA_DAY, 0))
            else -> super.onReceive(ctx, intent)
        }
    }
}
