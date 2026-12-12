package kz.fangapp.delivery.data.remote

import androidx.compose.runtime.mutableStateOf
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.BuildConfig
import kz.fangapp.delivery.data.state.CartManager
import kz.fangapp.delivery.data.state.LocationManager
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Delivery price from the server (POST /api/v1/delivery/quote): distance tariff, cheaper for a bigger
 * basket (free from the venue's threshold), a small-basket surcharge and a high-demand multiplier.
 */
data class DeliveryQuote(
    val fee: Double,
    val smallOrderFee: Double,
    val smallOrderThreshold: Double,
    val distanceKm: Double?,
    val distanceEstimated: Boolean,
    val surge: Boolean,
    val addForNextStep: Double?,
    val nextStepFee: Double?,
)

object DeliveryQuoteClient {
    private val base = BuildConfig.API_BASE_URL.trimEnd('/')

    val quote = mutableStateOf<DeliveryQuote?>(null)
    val outOfZone = mutableStateOf(false)

    /** Prices the current cart for the selected address and puts the result into [CartManager]. */
    suspend fun refresh() {
        val restaurant = CartManager.activeRestaurant ?: return
        val address = LocationManager.selectedAddress.value
        val point: Pair<Double, Double>? = if (LocationManager.hasCoordinates.value) {
            LocationManager.latitude.value to LocationManager.longitude.value
        } else {
            runCatching { DGISClient.geocode(address) }.getOrNull()
        }
        val body = JSONObject()
            .put("cafeId", restaurant.backendId ?: restaurant.id)
            .put("itemsTotal", CartManager.subtotal)
        point?.let { body.put("latitude", it.first).put("longitude", it.second) }

        val json = withContext(Dispatchers.IO) {
            runCatching {
                val conn = (URL("$base/api/v1/delivery/quote").openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 6000
                    readTimeout = 6000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                }
                conn.outputStream.use { it.write(body.toString().toByteArray()) }
                val text = if (conn.responseCode == 200) conn.inputStream.bufferedReader().use { it.readText() } else null
                conn.disconnect()
                text?.let { JSONObject(it) }
            }.getOrNull()
        } ?: return // server unreachable: keep the venue's own price

        if (json.optBoolean("outOfZone")) {
            outOfZone.value = true
            quote.value = null
            return
        }
        outOfZone.value = false
        val q = DeliveryQuote(
            fee = json.optDouble("fee", restaurant.deliveryFee),
            smallOrderFee = json.optDouble("smallOrderFee", 0.0),
            smallOrderThreshold = json.optDouble("smallOrderThreshold", 0.0),
            distanceKm = if (json.isNull("distanceKm")) null else json.optDouble("distanceKm"),
            distanceEstimated = json.optBoolean("distanceEstimated", true),
            surge = !json.isNull("surgeLabel"),
            addForNextStep = if (json.isNull("addForNextStep")) null else json.optDouble("addForNextStep"),
            nextStepFee = if (json.isNull("nextStepFee")) null else json.optDouble("nextStepFee"),
        )
        quote.value = q
        CartManager.deliveryFee.value = q.fee
        CartManager.smallOrderFee.value = q.smallOrderFee
    }
}
