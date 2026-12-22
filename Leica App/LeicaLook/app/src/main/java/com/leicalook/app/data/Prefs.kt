package com.leicalook.app.data

import android.content.Context
import com.leicalook.app.engine.DateMode
import com.leicalook.app.engine.ExifMode
import com.leicalook.app.engine.OutFormat

class Prefs(ctx: Context) {
    private val sp = ctx.getSharedPreferences("settings", Context.MODE_PRIVATE)

    var format: OutFormat
        get() = runCatching { OutFormat.valueOf(sp.getString("format", null) ?: "") }.getOrDefault(OutFormat.JPEG100)
        set(v) { sp.edit().putString("format", v.name).apply() }

    var exif: ExifMode
        get() = runCatching { ExifMode.valueOf(sp.getString("exif", null) ?: "") }.getOrDefault(ExifMode.KEEP)
        set(v) { sp.edit().putString("exif", v.name).apply() }

    var dateMode: DateMode
        get() = runCatching { DateMode.valueOf(sp.getString("dateMode", null) ?: "") }.getOrDefault(DateMode.SAVE_TIME)
        set(v) { sp.edit().putString("dateMode", v.name).apply() }
}
