package com.hung.vibefood.net

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.hung.vibefood.BuildConfig
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

data class GPlace(
    val id: String,
    val name: String,
    val address: String,
    val lat: Double,
    val lng: Double,
    val rating: Double?,
    val ratingCount: Int?,
    val phone: String?,
    val primaryType: String?,
    val types: List<String>,
)

data class GeoResult(val address: String, val lat: Double, val lng: Double)

class ApiException(message: String) : Exception(message)

/**
 * Gọi Places API (New) và Geocoding API bằng REST.
 * Quá 8 giây là hủy (callTimeout), không tự thử lại.
 */
class GoogleApi(context: Context) {
    /** Key nhập trong Cài đặt; để trống thì dùng key trong local.properties. */
    @Volatile var userKey: String = ""
    private val key get() = userKey.trim().ifBlank { BuildConfig.MAPS_API_KEY }
    private val pkg = context.packageName
    private val sha1 = signingSha1(context)

    private val http = OkHttpClient.Builder()
        .callTimeout(8, TimeUnit.SECONDS)
        .retryOnConnectionFailure(false)
        .build()

    val hasKey get() = key.isNotBlank()

    // Chỉ lấy đúng các trường cần, không giờ mở cửa / review → giữ ở mức giá thấp nhất có thể.
    private val fieldMask = listOf(
        "id", "displayName", "formattedAddress", "location", "rating",
        "userRatingCount", "nationalPhoneNumber", "types", "primaryType",
    ).joinToString(",") { "places.$it" }

    private fun circle(lat: Double, lng: Double, r: Int) = JSONObject().put(
        "circle", JSONObject()
            .put("center", JSONObject().put("latitude", lat).put("longitude", lng))
            .put("radius", r.toDouble())
    )

    fun nearby(lat: Double, lng: Double, radiusM: Int, types: List<String>): List<GPlace> {
        val body = JSONObject()
            .put("includedTypes", JSONArray(types))
            .put("maxResultCount", 20)
            .put("languageCode", "vi")
            .put("regionCode", "VN")
            .put("rankPreference", "POPULARITY")
            .put("locationRestriction", circle(lat, lng, radiusM.coerceAtMost(50_000)))
        return parsePlaces(postPlaces("places:searchNearby", body))
    }

    fun text(query: String, lat: Double, lng: Double, radiusM: Int): List<GPlace> {
        val body = JSONObject()
            .put("textQuery", query)
            .put("pageSize", 20)
            .put("languageCode", "vi")
            .put("regionCode", "VN")
            .put("locationBias", circle(lat, lng, radiusM.coerceAtMost(50_000)))
        return parsePlaces(postPlaces("places:searchText", body))
    }

    private fun postPlaces(path: String, body: JSONObject): JSONObject {
        val req = Request.Builder()
            .url("https://places.googleapis.com/v1/$path")
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .header("X-Goog-Api-Key", key)
            .header("X-Goog-FieldMask", fieldMask)
            .androidHeaders()
            .build()
        http.newCall(req).execute().use { res ->
            val text = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw ApiException("HTTP ${res.code}: ${errorMessage(text)}")
            return JSONObject(text.ifBlank { "{}" })
        }
    }

    private fun parsePlaces(json: JSONObject): List<GPlace> {
        val arr = json.optJSONArray("places") ?: return emptyList()
        return (0 until arr.length()).mapNotNull { i ->
            val p = arr.getJSONObject(i)
            val loc = p.optJSONObject("location") ?: return@mapNotNull null
            GPlace(
                id = p.getString("id"),
                name = p.optJSONObject("displayName")?.optString("text").orEmpty(),
                address = p.optString("formattedAddress"),
                lat = loc.getDouble("latitude"),
                lng = loc.getDouble("longitude"),
                rating = if (p.has("rating")) p.getDouble("rating") else null,
                ratingCount = if (p.has("userRatingCount")) p.getInt("userRatingCount") else null,
                phone = p.optString("nationalPhoneNumber").ifBlank { null },
                primaryType = p.optString("primaryType").ifBlank { null },
                types = p.optJSONArray("types")?.let { t -> (0 until t.length()).map { t.getString(it) } } ?: emptyList(),
            )
        }
    }

    /** Geocoding API; trả về null nếu không tìm thấy. */
    fun geocode(address: String): GeoResult? {
        val url = "https://maps.googleapis.com/maps/api/geocode/json?language=vi&region=vn" +
            "&address=${URLEncoder.encode(address, "UTF-8")}&key=$key"
        val req = Request.Builder().url(url).androidHeaders().build()
        http.newCall(req).execute().use { res ->
            val json = JSONObject(res.body?.string().orEmpty().ifBlank { "{}" })
            when (val status = json.optString("status")) {
                "OK" -> Unit
                "ZERO_RESULTS" -> return null
                else -> throw ApiException("$status ${json.optString("error_message")}")
            }
            val r = json.getJSONArray("results").getJSONObject(0)
            val loc = r.getJSONObject("geometry").getJSONObject("location")
            return GeoResult(r.getString("formatted_address"), loc.getDouble("lat"), loc.getDouble("lng"))
        }
    }

    // Key giới hạn theo ứng dụng Android: gọi REST phải tự gửi package + SHA-1.
    private fun Request.Builder.androidHeaders() = apply {
        header("X-Android-Package", pkg)
        sha1?.let { header("X-Android-Cert", it) }
    }

    private fun errorMessage(text: String) =
        runCatching { JSONObject(text).getJSONObject("error").getString("message") }.getOrDefault(text.take(200))

    private companion object {
        @Suppress("DEPRECATION")
        fun signingSha1(context: Context): String? = runCatching {
            val pm = context.packageManager
            val sig = if (Build.VERSION.SDK_INT >= 28) {
                pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo!!.apkContentsSigners.first()
            } else {
                pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNATURES).signatures!!.first()
            }
            MessageDigest.getInstance("SHA-1").digest(sig.toByteArray())
                .joinToString("") { "%02X".format(it) }
        }.getOrNull()
    }
}
