package kz.fangapp.delivery.data.state

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kz.fangapp.delivery.data.model.FoodCategory
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.remote.CatalogClient
import java.io.File

/**
 * Venues, menus and home categories loaded from the backend (PostgreSQL). The last good response
 * is kept on disk so the app opens with the catalog even without a connection.
 */
object CatalogStore {
    enum class Status { LOADING, READY, ERROR }

    var restaurants by mutableStateOf<List<Restaurant>>(emptyList())
        private set
    var categories by mutableStateOf<List<FoodCategory>>(emptyList())
        private set
    var status by mutableStateOf(Status.LOADING)
        private set

    private var cacheFile: File? = null

    fun init(context: Context) {
        if (cacheFile != null) return
        cacheFile = File(context.filesDir, "catalog_cache.json")
        cacheFile?.takeIf { it.exists() }?.let { f ->
            runCatching { apply(CatalogClient.parse(f.readText())) }
        }
    }

    suspend fun refresh() {
        if (restaurants.isEmpty()) status = Status.LOADING
        val json = CatalogClient.fetchJson()
        val parsed = json?.let { runCatching { CatalogClient.parse(it) }.getOrNull() }
        if (parsed != null) {
            apply(parsed)
            runCatching { cacheFile?.writeText(json) }
        } else if (restaurants.isEmpty()) {
            status = Status.ERROR
        }
    }

    fun restaurant(id: String): Restaurant? = restaurants.firstOrNull { it.id == id }

    private fun apply(c: CatalogClient.Catalog) {
        categories = c.categories
        restaurants = c.restaurants
        status = Status.READY
    }
}
