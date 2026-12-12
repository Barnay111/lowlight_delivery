package kz.fangapp.delivery.data.state

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.BuildConfig
import kz.fangapp.delivery.data.model.LoyaltyBalance
import kz.fangapp.delivery.data.model.Restaurant
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import kotlin.math.floor

/**
 * The client's bonus balance at every venue. Bonuses earned at a venue are spent only there.
 *
 * The backend is the source of truth (GET /loyalty/balances). Orders the backend never accepted
 * (offline / demo checkout) go to a local ledger kept under the same rules, and are added on top.
 * An order lives either on the server or in the local ledger, so nothing is counted twice.
 * Call [init] once from the Activity.
 */
object LoyaltyManager {
    /** One movement in the local ledger: + accrual, − redemption. Times are epoch millis. */
    data class LocalEntry(
        val venueKey: String,
        val venueName: String,
        val orderId: String,
        val amount: Double,
        /** Any order at the venue restarts the expiry countdown */
        val orderedAt: Long,
        /** Accruals count only after delivery */
        val effectiveAt: Long,
        /** Venue rules at order time, so the balance stays usable if the venue pauses its program */
        val maxRedeemPercent: Double,
        val inactivityExpiryDays: Int
    )

    /** One venue in "Мои бонусы" */
    data class VenueBalance(
        val venueKey: String,
        val name: String,
        val balance: Double,
        val pending: Double,
        val expiresAt: Long?,
        val maxRedeemPercent: Double?
    )

    /** Orders count as delivered an hour after checkout until real statuses come from the backend */
    private const val LOCAL_DELIVERY_DELAY_MS = 60 * 60 * 1000L
    private const val DAY_MS = 86_400_000L
    private const val KEY_LEDGER = "loyalty_ledger_v1"

    var server by mutableStateOf<Map<String, LoyaltyBalance>>(emptyMap())
        private set
    var local by mutableStateOf<List<LocalEntry>>(emptyList())
        private set

    private var prefs: SharedPreferences? = null
    private val apiRoot = BuildConfig.API_BASE_URL.trimEnd('/') + "/api/v1"

    fun init(context: Context) {
        if (prefs != null) return
        val p = context.applicationContext.getSharedPreferences("loyalty", Context.MODE_PRIVATE)
        prefs = p
        local = runCatching {
            val arr = JSONArray(p.getString(KEY_LEDGER, "[]"))
            (0 until arr.length()).map { i ->
                val o = arr.getJSONObject(i)
                LocalEntry(
                    venueKey = o.getString("venueKey"),
                    venueName = o.optString("venueName"),
                    orderId = o.optString("orderId"),
                    amount = o.getDouble("amount"),
                    orderedAt = o.getLong("orderedAt"),
                    effectiveAt = o.getLong("effectiveAt"),
                    maxRedeemPercent = o.getDouble("maxRedeemPercent"),
                    inactivityExpiryDays = o.getInt("inactivityExpiryDays")
                )
            }
        }.getOrDefault(emptyList())
    }

    // ---- Balances -----------------------------------------------------------------------

    /** Spendable balance at the venue right now */
    fun balance(venueKey: String, now: Long = System.currentTimeMillis()): Double =
        maxOf(0.0, (server[venueKey]?.balance ?: 0.0) + localBalance(venueKey, now))

    /** Bonuses from local orders not delivered yet */
    fun pending(venueKey: String, now: Long = System.currentTimeMillis()): Double =
        local.filter { it.venueKey == venueKey && it.amount > 0 && it.effectiveAt > now }.sumOf { it.amount }

    val totalBalance: Double
        get() = venueKeys().sumOf { balance(it) }

    /** Venues where the client has a balance or bonuses on the way, biggest first */
    fun venues(): List<VenueBalance> {
        val now = System.currentTimeMillis()
        return venueKeys().mapNotNull { key ->
            val bal = balance(key, now)
            val pend = pending(key, now)
            if (bal <= 0 && pend <= 0) return@mapNotNull null
            VenueBalance(
                venueKey = key,
                name = CatalogStore.restaurant(key)?.name ?: server[key]?.restaurantName
                    ?: local.lastOrNull { it.venueKey == key }?.venueName ?: key,
                balance = bal,
                pending = pend,
                expiresAt = expiresAt(key),
                maxRedeemPercent = maxRedeemPercent(key)
            )
        }.sortedByDescending { it.balance + it.pending }
    }

    /** Most the client can pay with bonuses on this order: limited by the balance and the venue's cap */
    fun maxRedeemable(restaurant: Restaurant, itemsTotal: Double): Double {
        val percent = maxRedeemPercent(restaurant.id) ?: return 0.0
        return minOf(balance(restaurant.id), floor(itemsTotal * percent / 100))
    }

    // ---- Server -------------------------------------------------------------------------

    suspend fun refresh() {
        val token = AuthManager.accessToken ?: return
        val json = withContext(Dispatchers.IO) {
            runCatching {
                val conn = (URL("$apiRoot/loyalty/balances").openConnection() as HttpURLConnection).apply {
                    connectTimeout = 6000
                    readTimeout = 10000
                    setRequestProperty("Accept", "application/json")
                    setRequestProperty("Authorization", "Bearer $token")
                }
                try {
                    if (conn.responseCode == 200) conn.inputStream.bufferedReader().use { it.readText() } else null
                } finally {
                    conn.disconnect()
                }
            }.getOrNull()
        } ?: return
        val rows = runCatching {
            val arr = JSONArray(json)
            (0 until arr.length()).map { i ->
                val o = arr.getJSONObject(i)
                LoyaltyBalance(
                    restaurantId = o.getString("restaurantId"),
                    venueKey = o.optStringOrNull("venueKey"),
                    restaurantName = o.optStringOrNull("restaurantName"),
                    balance = o.getDouble("balance"),
                    expiresAt = o.optStringOrNull("expiresAt"),
                    accruing = o.optBoolean("accruing"),
                    accrualPercent = o.optDoubleOrNull("accrualPercent"),
                    maxRedeemPercent = o.optDoubleOrNull("maxRedeemPercent")
                )
            }
        }.getOrNull() ?: return
        server = rows.associateBy { it.venueKey ?: it.restaurantId }
    }

    /** Signed out: server balances belong to the previous account */
    fun reset() {
        server = emptyMap()
    }

    // ---- Offline orders -----------------------------------------------------------------

    /** Order the backend did not take: spend now, credit after delivery */
    fun recordOfflineOrder(orderId: String, restaurant: Restaurant, itemsTotal: Double, bonusSpent: Double) {
        val rules = restaurant.loyalty
        val maxPercent = maxRedeemPercent(restaurant.id) ?: 0.0
        val expiryDays = rules?.inactivityExpiryDays ?: lastEntry(restaurant.id)?.inactivityExpiryDays ?: 180
        val now = System.currentTimeMillis()
        fun entry(amount: Double, effectiveAt: Long) = LocalEntry(
            restaurant.id, restaurant.name, orderId, amount, now, effectiveAt, maxPercent, expiryDays
        )
        val added = mutableListOf<LocalEntry>()
        if (bonusSpent > 0) added += entry(-bonusSpent, now)
        if (rules != null) {
            val earned = rules.bonusToEarn(itemsTotal, bonusSpent)
            if (earned > 0) added += entry(earned, now + LOCAL_DELIVERY_DELAY_MS)
        }
        if (added.isEmpty()) return
        local = local + added
        save()
    }

    // ---- Internals ----------------------------------------------------------------------

    private fun venueKeys(): Set<String> = server.keys + local.map { it.venueKey }

    private fun lastEntry(key: String): LocalEntry? = local.lastOrNull { it.venueKey == key }

    /** Current rules, else the server's, else the last ones seen locally (venue paused its program) */
    private fun maxRedeemPercent(key: String): Double? =
        CatalogStore.restaurant(key)?.loyalty?.maxRedeemPercent
            ?: server[key]?.maxRedeemPercent
            ?: lastEntry(key)?.maxRedeemPercent

    private fun localBalance(key: String, now: Long): Double {
        val entries = local.filter { it.venueKey == key }
        val expiry = localExpiry(entries) ?: return 0.0
        if (expiry <= now) return 0.0
        return entries.filter { it.effectiveAt <= now }.sumOf { it.amount }
    }

    private fun localExpiry(entries: List<LocalEntry>): Long? {
        val last = entries.maxByOrNull { it.orderedAt } ?: return null
        val days = CatalogStore.restaurant(last.venueKey)?.loyalty?.inactivityExpiryDays ?: last.inactivityExpiryDays
        return last.orderedAt + days * DAY_MS
    }

    private fun expiresAt(key: String): Long? {
        val serverDate = server[key]?.expiresAt?.let(::parseUtc)
        val localDate = localExpiry(local.filter { it.venueKey == key })
        return listOfNotNull(serverDate, localDate).maxOrNull()
    }

    /** "2027-06-01T10:00:00.123456Z" → epoch millis (java.time needs API 26, minSdk is 24) */
    private fun parseUtc(iso: String): Long? = runCatching {
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
            .parse(iso.take(19))?.time
    }.getOrNull()

    private fun save() {
        val arr = JSONArray()
        local.forEach {
            arr.put(
                JSONObject()
                    .put("venueKey", it.venueKey).put("venueName", it.venueName).put("orderId", it.orderId)
                    .put("amount", it.amount).put("orderedAt", it.orderedAt).put("effectiveAt", it.effectiveAt)
                    .put("maxRedeemPercent", it.maxRedeemPercent).put("inactivityExpiryDays", it.inactivityExpiryDays)
            )
        }
        prefs?.edit()?.putString(KEY_LEDGER, arr.toString())?.apply()
    }

    private fun JSONObject.optStringOrNull(k: String): String? = if (isNull(k)) null else optString(k, null)
    private fun JSONObject.optDoubleOrNull(k: String): Double? = if (isNull(k) || !has(k)) null else getDouble(k)
}
