package kz.fangapp.delivery.data.remote

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.BuildConfig
import kz.fangapp.delivery.data.state.AppLanguage
import kz.fangapp.delivery.data.state.LocalizationManager
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap

/**
 * 2GIS Catalog API 3.0 (geocoding + address suggestions).
 * The key comes from BuildConfig.DGIS_API_KEY (`dgis.apiKey` in local.properties).
 * Without a key every call returns null/empty and callers fall back to Android's Geocoder.
 */
object DGISClient {
    data class Place(val title: String, val subtitle: String, val lat: Double, val lon: Double)

    private const val BASE = "https://catalog.api.2gis.com/3.0"
    private val key: String? = BuildConfig.DGIS_API_KEY.trim().ifEmpty { null }
    private val reverseCache = ConcurrentHashMap<String, String>()
    private val searchCache = ConcurrentHashMap<String, List<Place>>()

    val isEnabled: Boolean get() = key != null

    private val locale: String
        get() = if (LocalizationManager.currentLanguage.value == AppLanguage.EN) "en_KZ" else "ru_KZ"

    /** Address of the nearest building/street: "Алматы, проспект Достык, 148" */
    suspend fun reverse(lat: Double, lon: Double): String? {
        val ck = String.format(Locale.US, "%.5f,%.5f|%s", lat, lon, locale)
        reverseCache[ck]?.let { return it }
        val first = items(
            "items/geocode", mapOf(
                "lat" to "$lat", "lon" to "$lon",
                "type" to "building,street", "radius" to "150",
                "fields" to "items.point,items.full_name,items.address"
            )
        )?.firstOrNull() ?: return null
        val result = first.optString("full_name").ifEmpty { null }
            ?: first.optString("address_name").ifEmpty { null }
            ?: first.optString("name").ifEmpty { null }
        result?.let { cache(reverseCache, ck, it) }
        return result
    }

    /** Coordinate of a text address */
    suspend fun geocode(address: String): Pair<Double, Double>? =
        items("items/geocode", mapOf("q" to address, "fields" to "items.point"))
            ?.firstNotNullOfOrNull { point(it) }

    /** Address / place suggestions near the given point */
    suspend fun search(text: String, nearLat: Double?, nearLon: Double?): List<Place> {
        val q = text.trim()
        if (q.length < 2) return emptyList()
        val ck = "${q.lowercase()}|$locale"
        searchCache[ck]?.let { return it }

        val query = mutableMapOf("q" to q, "fields" to "items.point,items.full_name", "page_size" to "10")
        if (nearLat != null && nearLon != null) query["location"] = "$nearLon,$nearLat"
        var places = items("suggests", query)?.mapNotNull { place(it) }.orEmpty()
        if (places.isEmpty()) {
            // Suggests often miss "street + house number": try the geocoder
            query.remove("page_size")
            places = items("items/geocode", query)?.mapNotNull { place(it) }.orEmpty()
        }
        if (places.isNotEmpty()) cache(searchCache, ck, places)
        return places
    }

    // Networking
    private suspend fun items(path: String, query: Map<String, String>): List<JSONObject>? {
        val key = key ?: return null
        val params = (query + mapOf("locale" to locale, "key" to key)).entries.joinToString("&") {
            "${it.key}=${URLEncoder.encode(it.value, "UTF-8")}"
        }
        return withContext(Dispatchers.IO) {
            runCatching {
                val conn = URL("$BASE/$path?$params").openConnection() as HttpURLConnection
                conn.connectTimeout = 6000
                conn.readTimeout = 6000
                try {
                    val body = (if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream)
                        ?.bufferedReader()?.use { it.readText() } ?: return@runCatching null
                    val json = JSONObject(body)
                    if (json.optJSONObject("meta")?.optInt("code") != 200) return@runCatching null
                    val arr = json.optJSONObject("result")?.optJSONArray("items") ?: return@runCatching null
                    (0 until arr.length()).mapNotNull { arr.optJSONObject(it) }
                } finally {
                    conn.disconnect()
                }
            }.getOrNull()
        }
    }

    private fun point(item: JSONObject): Pair<Double, Double>? {
        val p = item.optJSONObject("point") ?: return null
        if (!p.has("lat") || !p.has("lon")) return null
        return p.getDouble("lat") to p.getDouble("lon")
    }

    private fun place(item: JSONObject): Place? {
        val (lat, lon) = point(item) ?: return null
        val name = item.optString("name").ifEmpty { null }
        val full = item.optString("full_name").ifEmpty { null }
        val title = full ?: name ?: return null
        val subtitle = item.optString("subtype_name").ifEmpty { null }
            ?: if (name != null && name != title) name else ""
        return Place(title, subtitle, lat, lon)
    }

    private fun <T> cache(map: ConcurrentHashMap<String, T>, k: String, v: T) {
        if (map.size > 2000) map.clear()
        map[k] = v
    }
}
