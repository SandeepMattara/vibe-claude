package com.hdc.leicalook.data

import android.content.Context
import com.hdc.leicalook.engine.DateMode
import com.hdc.leicalook.engine.ExifMode
import com.hdc.leicalook.engine.OutFormat
import java.util.Locale

class Prefs(ctx: Context) {
    private val sp = ctx.getSharedPreferences("settings", Context.MODE_PRIVATE)

    /** Mặc định: chất lượng cao nhất. */
    var format: OutFormat
        get() = runCatching { OutFormat.valueOf(sp.getString("format", null) ?: "") }.getOrDefault(OutFormat.JPEG100)
        set(v) { sp.edit().putString("format", v.name).apply() }

    var exif: ExifMode
        get() = runCatching { ExifMode.valueOf(sp.getString("exif", null) ?: "") }.getOrDefault(ExifMode.KEEP)
        set(v) { sp.edit().putString("exif", v.name).apply() }

    var dateMode: DateMode
        get() = runCatching { DateMode.valueOf(sp.getString("dateMode", null) ?: "") }.getOrDefault(DateMode.SAVE_TIME)
        set(v) { sp.edit().putString("dateMode", v.name).apply() }

    /** "vi" hoặc "en"; lần đầu theo ngôn ngữ của máy. */
    var lang: String
        get() = sp.getString("lang", null) ?: if (Locale.getDefault().language == "vi") "vi" else "en"
        set(v) { sp.edit().putString("lang", v).apply() }
}
