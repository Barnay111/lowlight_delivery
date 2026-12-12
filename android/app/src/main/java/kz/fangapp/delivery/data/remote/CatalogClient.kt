package kz.fangapp.delivery.data.remote

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.BuildConfig
import kz.fangapp.delivery.data.model.FoodCategory
import kz.fangapp.delivery.data.model.FoodMenuItem
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.model.VenueLoyalty
import kz.fangapp.delivery.data.model.WorkingDay
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/** GET /api/v1/catalog — venues, menus and home categories live in the backend's PostgreSQL. */
object CatalogClient {
    private val base = BuildConfig.API_BASE_URL.trimEnd('/')

    data class Catalog(val categories: List<FoodCategory>, val restaurants: List<Restaurant>)

    /** Raw JSON of the catalog, or null when the server is unreachable / answered with an error. */
    suspend fun fetchJson(): String? = withContext(Dispatchers.IO) {
        runCatching {
            val conn = (URL("$base/api/v1/catalog").openConnection() as HttpURLConnection).apply {
                connectTimeout = 6000
                readTimeout = 15000
                setRequestProperty("Accept", "application/json")
            }
            try {
                if (conn.responseCode in 200..299) conn.inputStream.bufferedReader().use { it.readText() } else null
            } finally {
                conn.disconnect()
            }
        }.getOrNull()
    }

    /** "/catalog/x.jpg" → absolute URL on the backend */
    fun absolute(path: String?): String = when {
        path.isNullOrBlank() -> ""
        path.startsWith("http") -> path
        else -> base + path
    }

    fun parse(json: String): Catalog {
        val root = JSONObject(json)
        val categories = root.getJSONArray("categories").objects().map {
            FoodCategory(
                id = it.getString("id"),
                nameRu = it.str("nameRu"),
                nameKk = it.str("nameKk"),
                nameEn = it.str("nameEn"),
                imageResName = absolute(it.optStringOrNull("imageUrl")),
                iconEmoji = it.optStringOrNull("emoji") ?: "🍽"
            )
        }
        val restaurants = root.getJSONArray("restaurants").objects().map { r ->
            val sections = r.getJSONArray("sections").objects().associateBy { it.getString("id") }
            val appId = r.getString("id")
            Restaurant(
                id = appId,
                backendId = r.optStringOrNull("uuid"),
                name = r.str("name"),
                rating = r.optDouble("rating", 0.0).let { if (it.isNaN()) 0.0 else it },
                reviewsCount = r.optInt("reviewsCount"),
                deliveryTimeMin = r.optInt("deliveryTimeMin", 30),
                deliveryTimeMax = r.optInt("deliveryTimeMax", 40),
                cuisineTypeRu = r.str("cuisineRu"),
                cuisineTypeKk = r.str("cuisineKk"),
                cuisineTypeEn = r.str("cuisineEn"),
                imageResName = absolute(r.optStringOrNull("imageUrl")),
                bannerResName = absolute(r.optStringOrNull("bannerUrl")),
                address = r.str("address"),
                city = r.optStringOrNull("city") ?: "Алматы",
                deliveryFee = r.optDouble("deliveryFee", 600.0),
                freeDeliveryThreshold = r.optDouble("freeDeliveryThreshold", 6000.0),
                isOpen = r.optBoolean("open", true),
                deliveryEnabled = r.optBoolean("deliveryEnabled", true),
                deliveryByVenue = r.optBoolean("deliveryByVenue", false),
                tags = r.getJSONArray("tags").let { a -> (0 until a.length()).map { a.getString(it) } },
                phone = r.optStringOrNull("phone"),
                workingHours = r.optJSONArray("workingHours")?.objects()?.map { w ->
                    WorkingDay(
                        dayOfWeek = w.getInt("dayOfWeek"),
                        open = w.optStringOrNull("open"),
                        close = w.optStringOrNull("close"),
                        dayOff = w.optBoolean("dayOff", false)
                    )
                } ?: emptyList(),
                loyalty = r.optJSONObject("loyalty")?.let { l ->
                    VenueLoyalty(
                        accrualPercent = l.getDouble("accrualPercent"),
                        maxRedeemPercent = l.getDouble("maxRedeemPercent"),
                        inactivityExpiryDays = l.getInt("inactivityExpiryDays")
                    )
                },
                menuItems = r.getJSONArray("menuItems").objects().map { m ->
                    val sec = sections[m.optStringOrNull("sectionId")]
                    FoodMenuItem(
                        id = m.getString("id"),
                        restaurantId = appId,
                        categoryId = m.optStringOrNull("categoryKey") ?: "",
                        nameRu = m.str("nameRu"),
                        nameKk = m.str("nameKk"),
                        nameEn = m.str("nameEn"),
                        descriptionRu = m.str("descriptionRu"),
                        descriptionKk = m.str("descriptionKk"),
                        descriptionEn = m.str("descriptionEn"),
                        price = m.getDouble("price"),
                        originalPrice = if (m.isNull("originalPrice")) null else m.getDouble("originalPrice"),
                        rating = if (m.isNull("rating")) 0.0 else m.getDouble("rating"),
                        reviewsCount = m.optInt("reviewsCount"),
                        imageResName = absolute(m.optStringOrNull("imageUrl")),
                        isPopular = m.optBoolean("popular"),
                        preparationTime = if (m.isNull("preparationTime")) null else m.getInt("preparationTime"),
                        sectionRu = sec?.optStringOrNull("nameRu"),
                        sectionKk = sec?.optStringOrNull("nameKk"),
                        sectionEn = sec?.optStringOrNull("nameEn"),
                        weight = m.optStringOrNull("weight"),
                        optionsEnabled = m.optBoolean("optionsEnabled")
                    )
                }
            )
        }
        return Catalog(categories, restaurants)
    }

    private fun JSONArray.objects(): List<JSONObject> = (0 until length()).map { getJSONObject(it) }
    private fun JSONObject.optStringOrNull(k: String): String? = if (isNull(k)) null else optString(k).ifEmpty { null }
    private fun JSONObject.str(k: String): String = optStringOrNull(k) ?: ""
}
