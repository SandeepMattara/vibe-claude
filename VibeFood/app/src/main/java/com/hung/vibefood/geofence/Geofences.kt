package com.hung.vibefood.geofence

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import com.hung.vibefood.R
import com.hung.vibefood.VibeFoodApp
import com.hung.vibefood.data.ManualPlace
import com.hung.vibefood.location.LatLng
import com.hung.vibefood.util.Geo
import com.hung.vibefood.util.Intents
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

/**
 * Thông báo khi vào bán kính 200 m của quán tự thêm. Geofencing do Play services
 * chạy trên máy nên hoạt động cả khi offline. Giới hạn 100 quán (gần nhất trước).
 */
object Geofences {
    const val RADIUS_M = 200f
    private const val MAX = 100
    const val CHANNEL = "near_place"

    private fun pendingIntent(context: Context) = PendingIntent.getBroadcast(
        context, 0, Intent(context, GeofenceReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
    )

    fun canRun(context: Context): Boolean {
        val fine = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION)
        val bg = if (Build.VERSION.SDK_INT >= 29)
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        else PackageManager.PERMISSION_GRANTED
        return fine == PackageManager.PERMISSION_GRANTED && bg == PackageManager.PERMISSION_GRANTED
    }

    @SuppressLint("MissingPermission")
    suspend fun sync(context: Context, places: List<ManualPlace>, near: LatLng?) {
        val client = LocationServices.getGeofencingClient(context)
        runCatching { client.removeGeofences(pendingIntent(context)).await() }
        if (!canRun(context)) return
        val withCoords = places.filter { it.lat != null && it.lng != null }
            .sortedBy { p -> near?.let { Geo.distance(it.lat, it.lng, p.lat!!, p.lng!!) } ?: 0.0 }
            .take(MAX)
        if (withCoords.isEmpty()) return
        val fences = withCoords.map {
            Geofence.Builder()
                .setRequestId(it.id.toString())
                .setCircularRegion(it.lat!!, it.lng!!, RADIUS_M)
                .setExpirationDuration(Geofence.NEVER_EXPIRE)
                .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER)
                .build()
        }
        val req = GeofencingRequest.Builder()
            .setInitialTrigger(0) // không báo ngay các quán mình đang đứng sẵn trong vùng
            .addGeofences(fences)
            .build()
        runCatching { client.addGeofences(req, pendingIntent(context)).await() }
    }

    suspend fun clear(context: Context) {
        runCatching { LocationServices.getGeofencingClient(context).removeGeofences(pendingIntent(context)).await() }
    }

    fun ensureChannel(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Gần quán của tôi", NotificationManager.IMPORTANCE_HIGH))
    }
}

class GeofenceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError() || event.geofenceTransition != Geofence.GEOFENCE_TRANSITION_ENTER) return
        val ids = event.triggeringGeofences.orEmpty().mapNotNull { it.requestId.toLongOrNull() }
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val dao = (context.applicationContext as VibeFoodApp).repo.db.manual()
                ids.mapNotNull { dao.byId(it) }.forEach { notify(context, it) }
            } finally {
                pending.finish()
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun notify(context: Context, p: ManualPlace) {
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        Geofences.ensureChannel(context)
        // Bấm thông báo mở thẳng chỉ đường
        val nav = PendingIntent.getActivity(
            context, p.id.toInt(), Intents.navigation(p.lat, p.lng, p.address),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val n = NotificationCompat.Builder(context, Geofences.CHANNEL)
            .setSmallIcon(R.drawable.ic_launcher)
            .setContentTitle("Gần ${p.name}")
            .setContentText("${p.category} · ${p.address}")
            .setContentIntent(nav)
            .setAutoCancel(true)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(p.id.toInt(), n)
    }
}

/** Geofence bị xóa khi khởi động lại máy → đăng ký lại. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val repo = (context.applicationContext as VibeFoodApp).repo
                if (repo.settings.current().geofenceEnabled)
                    Geofences.sync(context, repo.db.manual().allOnce(), null)
            } finally {
                pending.finish()
            }
        }
    }
}
