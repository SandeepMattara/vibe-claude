package com.hung.notificationhub.data

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Drawable
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

data class InstalledApp(
    val packageName: String,
    val label: String,
    val icon: Drawable,
)

class InstalledAppsRepository(private val context: Context) {

    private val pm: PackageManager get() = context.packageManager
    private val labelCache = HashMap<String, String>()

    /** Liệt kê app có icon launcher (nhờ khai báo <queries> MAIN/LAUNCHER trong Manifest). */
    suspend fun launcherApps(): List<InstalledApp> = withContext(Dispatchers.IO) {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val infos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION") pm.queryIntentActivities(intent, 0)
        }
        infos
            .distinctBy { it.activityInfo.packageName }
            .filter { it.activityInfo.packageName != context.packageName }
            .map {
                InstalledApp(
                    packageName = it.activityInfo.packageName,
                    label = it.loadLabel(pm).toString(),
                    icon = it.loadIcon(pm),
                )
            }
            .sortedBy { it.label.lowercase() }
    }

    fun labelOf(packageName: String): String = synchronized(labelCache) {
        labelCache.getOrPut(packageName) {
            runCatching {
                pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
            }.getOrDefault(packageName)
        }
    }

    fun iconOf(packageName: String): Drawable? =
        runCatching { pm.getApplicationIcon(packageName) }.getOrNull()

    companion object {
        /** Gợi ý sẵn trên màn hình Chọn app (không tự bật). */
        val SUGGESTED = listOf(
            "com.facebook.katana",
            "com.facebook.orca",
            "com.zing.zalo",
            "com.google.android.gm",
        )
    }
}
