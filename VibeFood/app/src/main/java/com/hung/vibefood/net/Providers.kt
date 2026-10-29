package com.hung.vibefood.net

import okhttp3.FormBody
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.text.Normalizer
import java.util.concurrent.TimeUnit

/** Một quán trả về từ một nguồn API, cùng các trường như quán nhập tay (+ rating nếu nguồn có). */
data class ApiPlace(
    /** "<nguồn>:<id>", ví dụ "osm:node/123". */
    val id: String,
    val source: String,
    val name: String,
    val address: String,
    val lat: Double,
    val lng: Double,
    val phone: String?,
    val types: List<String>,
    val rating: Double? = null,
    val ratingCount: Int? = null,
)

data class GeoResult(val address: String, val lat: Double, val lng: Double)

class ApiException(message: String) : Exception(message)

interface PlaceProvider {
    val name: String
    /** Một request cho một loại/món, tối đa ~20 quán. Không tự thử lại. */
    fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace>
}

internal val UA = "VibeFood/1.0 (personal app)"

/** Quá 8 giây là coi như lỗi → app chuyển sang dữ liệu offline. */
internal fun httpClient(seconds: Long = 8) = OkHttpClient.Builder()
    .callTimeout(seconds, TimeUnit.SECONDS)
    .retryOnConnectionFailure(false)
    .build()

private fun enc(s: String) = URLEncoder.encode(s, "UTF-8")

private fun stripDiacritics(s: String) =
    Normalizer.normalize(s.replace('đ', 'd').replace('Đ', 'D'), Normalizer.Form.NFD).replace(Regex("\\p{Mn}+"), "")

private fun OkHttpClient.json(req: Request, label: String): String =
    newCall(req).execute().use { res ->
        val body = res.body?.string().orEmpty()
        if (!res.isSuccessful) throw ApiException("$label HTTP ${res.code}")
        body
    }

private fun JSONObject.str(key: String) = optString(key).takeIf { it.isNotBlank() && it != "null" }

// ---------------- 1. OpenStreetMap (Overpass) — miễn phí, không key ----------------

class OsmProvider : PlaceProvider {
    override val name = "OSM"
    private val http = httpClient()
    private val generic = mapOf(
        "Quán ăn" to """["amenity"~"^(restaurant|fast_food|food_court)$"]""",
        "Cafe" to """["amenity"="cafe"]""",
        "Tiệm bánh" to """["shop"~"^(bakery|pastry|confectionery)$"]""",
    )

    override fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace> {
        val around = "(around:$radiusM,$lat,$lng)"
        val body = generic[filter]?.let { "nwr$it$around;" } ?: run {
            val kw = listOf(filter, stripDiacritics(filter)).distinct().joinToString("|")
            """nwr["amenity"~"^(restaurant|fast_food|cafe|food_court)$"]["name"~"$kw",i]$around;"""
        }
        val q = "[out:json][timeout:7];($body);out center tags 40;"
        val req = Request.Builder().url("https://overpass-api.de/api/interpreter")
            .post(FormBody.Builder().add("data", q).build()).header("User-Agent", UA).build()
        val arr = JSONObject(http.json(req, name)).optJSONArray("elements") ?: JSONArray()
        return (0 until arr.length()).mapNotNull { i ->
            val e = arr.getJSONObject(i)
            val t = e.optJSONObject("tags") ?: return@mapNotNull null
            val c = e.optJSONObject("center")
            ApiPlace(
                id = "osm:${e.getString("type")}/${e.getLong("id")}", source = name,
                name = t.str("name") ?: return@mapNotNull null,
                address = listOf("addr:housenumber", "addr:street", "addr:district", "addr:city")
                    .mapNotNull { t.str(it) }.joinToString(", "),
                lat = if (e.has("lat")) e.getDouble("lat") else c?.getDouble("lat") ?: return@mapNotNull null,
                lng = if (e.has("lon")) e.getDouble("lon") else c?.getDouble("lon") ?: return@mapNotNull null,
                phone = t.str("phone") ?: t.str("contact:phone"),
                types = listOfNotNull(t.str("amenity"), t.str("shop")) + (t.str("cuisine")?.split(';') ?: emptyList()),
            )
        }
    }
}

// ---------------- 2. Geoapify — 3.000 credit/ngày, không cần thẻ ----------------

class GeoapifyProvider(private val key: String) : PlaceProvider {
    override val name = "Geoapify"
    private val http = httpClient()
    private val generic = mapOf(
        "Quán ăn" to "catering.restaurant,catering.fast_food,catering.food_court",
        "Cafe" to "catering.cafe",
        "Tiệm bánh" to "commercial.food_and_drink.bakery",
    )

    override fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace> {
        val cats = generic[filter] ?: "catering"
        val nameFilter = if (filter in generic) "" else "&name=${enc(filter)}"
        val url = "https://api.geoapify.com/v2/places?categories=$cats$nameFilter" +
            "&filter=circle:$lng,$lat,$radiusM&bias=proximity:$lng,$lat&limit=20&lang=vi&apiKey=${enc(key)}"
        val arr = JSONObject(http.json(Request.Builder().url(url).build(), name)).optJSONArray("features") ?: JSONArray()
        return (0 until arr.length()).mapNotNull { i ->
            val p = arr.getJSONObject(i).getJSONObject("properties")
            ApiPlace(
                id = "geoapify:${p.str("place_id") ?: return@mapNotNull null}", source = name,
                name = p.str("name") ?: return@mapNotNull null,
                address = p.str("address_line2") ?: p.str("formatted").orEmpty(),
                lat = p.getDouble("lat"), lng = p.getDouble("lon"),
                phone = p.optJSONObject("contact")?.str("phone"),
                types = p.optJSONArray("categories")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList(),
            )
        }
    }
}

// ---------------- 3. TomTom Search — 2.500 request/ngày, không cần thẻ ----------------

class TomTomProvider(private val key: String) : PlaceProvider {
    override val name = "TomTom"
    private val http = httpClient()
    private val generic = mapOf("Quán ăn" to "restaurant", "Cafe" to "café", "Tiệm bánh" to "bakery")

    override fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace> {
        val path = generic[filter]?.let { "categorySearch/${enc(it)}" } ?: "poiSearch/${enc(filter)}"
        val url = "https://api.tomtom.com/search/2/$path.json?key=${enc(key)}&lat=$lat&lon=$lng" +
            "&radius=$radiusM&limit=20&language=vi-VN&countrySet=VN"
        val arr = JSONObject(http.json(Request.Builder().url(url).build(), name)).optJSONArray("results") ?: JSONArray()
        return (0 until arr.length()).mapNotNull { i ->
            val r = arr.getJSONObject(i)
            val poi = r.optJSONObject("poi") ?: return@mapNotNull null
            val pos = r.getJSONObject("position")
            ApiPlace(
                id = "tomtom:${r.getString("id")}", source = name,
                name = poi.str("name") ?: return@mapNotNull null,
                address = r.optJSONObject("address")?.str("freeformAddress").orEmpty(),
                lat = pos.getDouble("lat"), lng = pos.getDouble("lon"),
                phone = poi.str("phone"),
                types = poi.optJSONArray("categories")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList(),
            )
        }
    }
}

// ---------------- 4. Foursquare Places — có hạn mức miễn phí, cần key ----------------

class FoursquareProvider(private val key: String) : PlaceProvider {
    override val name = "Foursquare"
    private val http = httpClient()
    private val generic = mapOf("Quán ăn" to "restaurant", "Cafe" to "cafe", "Tiệm bánh" to "bakery")

    override fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace> {
        val url = "https://places-api.foursquare.com/places/search?ll=$lat,$lng&radius=$radiusM&limit=20" +
            "&query=${enc(generic[filter] ?: filter)}"
        val req = Request.Builder().url(url)
            .header("Authorization", "Bearer $key")
            .header("X-Places-Api-Version", "2025-06-17")
            .header("Accept", "application/json")
            .build()
        val arr = JSONObject(http.json(req, name)).optJSONArray("results") ?: JSONArray()
        return (0 until arr.length()).mapNotNull { i ->
            val r = arr.getJSONObject(i)
            ApiPlace(
                id = "fsq:${r.str("fsq_place_id") ?: r.str("fsq_id") ?: return@mapNotNull null}", source = name,
                name = r.str("name") ?: return@mapNotNull null,
                address = r.optJSONObject("location")?.str("formatted_address").orEmpty(),
                lat = r.optDouble("latitude").takeUnless { it.isNaN() }
                    ?: r.optJSONObject("geocodes")?.optJSONObject("main")?.getDouble("latitude") ?: return@mapNotNull null,
                lng = r.optDouble("longitude").takeUnless { it.isNaN() }
                    ?: r.optJSONObject("geocodes")?.optJSONObject("main")?.getDouble("longitude") ?: return@mapNotNull null,
                phone = r.str("tel"),
                types = r.optJSONArray("categories")?.let { a -> (0 until a.length()).mapNotNull { a.getJSONObject(it).str("name") } } ?: emptyList(),
            )
        }
    }
}

// ---------------- 5. Apify Google Maps Scraper — có rating, tốn credit, chậm ----------------

/**
 * Chạy actor compass/crawler-google-places và đợi kết quả (run-sync).
 * Gói free của Apify có $5 credit/tháng; actor tính ~$0.004/quán → giới hạn 20 quán mỗi lần.
 * Mất cỡ 30–90 giây nên dùng timeout riêng.
 */
class ApifyProvider(private val token: String) : PlaceProvider {
    override val name = "Apify"
    private val http = httpClient(seconds = 120)

    override fun search(filter: String, lat: Double, lng: Double, radiusM: Int): List<ApiPlace> {
        val query = if (filter == "Quán ăn") "quán ăn" else filter
        val body = JSONObject()
            .put("searchStringsArray", JSONArray().put(query))
            .put("customGeolocation", JSONObject().put("type", "Point")
                .put("coordinates", JSONArray().put(lng).put(lat))
                .put("radiusKm", radiusM / 1000.0))
            .put("maxCrawledPlacesPerSearch", 20)
            .put("language", "vi")
            .put("skipClosedPlaces", false)
        val req = Request.Builder()
            .url("https://api.apify.com/v2/acts/compass~crawler-google-places/run-sync-get-dataset-items?timeout=110&token=${enc(token)}")
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .build()
        val arr = JSONArray(http.json(req, name).ifBlank { "[]" })
        return (0 until arr.length()).mapNotNull { i ->
            val r = arr.getJSONObject(i)
            val loc = r.optJSONObject("location") ?: return@mapNotNull null
            ApiPlace(
                id = "gmaps:${r.str("placeId") ?: return@mapNotNull null}", source = name,
                name = r.str("title") ?: return@mapNotNull null,
                address = r.str("address").orEmpty(),
                lat = loc.getDouble("lat"), lng = loc.getDouble("lng"),
                phone = r.str("phone"),
                types = listOfNotNull(r.str("categoryName")),
                rating = r.optDouble("totalScore").takeUnless { it.isNaN() || it == 0.0 },
                ratingCount = r.optInt("reviewsCount").takeIf { it > 0 },
            )
        }
    }
}

// ---------------- Địa chỉ → tọa độ: Nominatim (OSM), miễn phí ----------------

class NominatimGeocoder {
    private val http = httpClient()

    fun geocode(address: String): GeoResult? {
        val url = "https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=vn&accept-language=vi&q=${enc(address)}"
        val arr = JSONArray(http.json(Request.Builder().url(url).header("User-Agent", UA).build(), "Nominatim").ifBlank { "[]" })
        if (arr.length() == 0) return null
        val r = arr.getJSONObject(0)
        return GeoResult(r.getString("display_name"), r.getString("lat").toDouble(), r.getString("lon").toDouble())
    }
}

