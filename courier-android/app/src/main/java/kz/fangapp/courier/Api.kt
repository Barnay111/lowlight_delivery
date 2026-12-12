package kz.fangapp.courier

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant

// ---------- Models (mirror the backend courier DTOs) ----------

data class Venue(
    val name: String?, val address: String?, val phone: String?,
    val latitude: Double?, val longitude: Double?,
)

data class Item(val name: String, val quantity: Int)

data class CourierOrder(
    val id: String,
    val status: String,
    val venue: Venue?,
    val customerName: String?,
    val customerPhone: String?,
    val deliveryAddress: String?,
    val notes: String?,
    val items: List<Item>,
    val totalAmount: Double,
    val paymentMethod: String?,
    val cashToCollect: Double,
    val deliveryFee: Double,
    val commission: Double,
    val payout: Double,
    val deliveredAt: Instant?,
) {
    val shortNumber: String get() = "#" + id.replace("-", "").takeLast(5).uppercase()
    val itemsCount: Int get() = items.sumOf { it.quantity }
    val venueName: String get() = venue?.name ?: "Заведение"
    val step: Step
        get() = when (status) {
            "delivering" -> Step.TO_CLIENT
            "delivered" -> Step.DONE
            "cancelled" -> Step.CANCELLED
            "ready" -> Step.READY
            else -> Step.COOKING
        }

    enum class Step(val title: String) {
        COOKING("Готовится в заведении"),
        READY("Готов — заберите"),
        TO_CLIENT("Везу клиенту"),
        DONE("Доставлен"),
        CANCELLED("Отменён заведением"),
    }
}

data class CourierMe(
    val fullName: String?, val phone: String?, val email: String?,
    val onShift: Boolean, val commissionPercent: Int,
    val todayDeliveries: Int, val todayEarnings: Double,
)

data class Earnings(
    val deliveries: Int, val deliveryFees: Double, val commission: Double,
    val payout: Double, val orders: List<CourierOrder>,
)

enum class Period(val key: String, val title: String) {
    TODAY("today", "Сегодня"), WEEK("week", "7 дней"), MONTH("month", "30 дней")
}

class ApiException(val code: Int, message: String) : Exception(message)

// ---------- HTTP client for /api/v1/courier/* ----------

/**
 * Talks to the Lowlight backend. Tokens are kept in SharedPreferences so the courier
 * stays signed in; on 401 the access token is refreshed once and the call retried.
 */
class Api(context: Context, private val base: String = BuildConfig.API_BASE_URL) {
    private val prefs = context.getSharedPreferences("courier_auth", Context.MODE_PRIVATE)
    private val refreshLock = Mutex()

    private var access: String?
        get() = prefs.getString("access", null)
        set(v) = prefs.edit().putString("access", v).apply()
    private var refresh: String?
        get() = prefs.getString("refresh", null)
        set(v) = prefs.edit().putString("refresh", v).apply()

    val hasSession: Boolean get() = refresh != null

    suspend fun login(email: String, password: String): CourierMe {
        val body = JSONObject().put("email", email).put("password", password)
        val (code, text) = raw("POST", "/api/v1/auth/login", body.toString(), null)
        if (code !in 200..299) {
            throw ApiException(code, if (code in 400..499) "Неверная почта или пароль" else "Ошибка сервера ($code)")
        }
        saveTokens(JSONObject(text))
        return try {
            me()
        } catch (e: ApiException) {
            if (e.code == 403) {
                clear()
                throw ApiException(403, "Этот аккаунт не зарегистрирован как курьер.")
            }
            throw e
        }
    }

    suspend fun logout() {
        access?.let { runCatching { raw("POST", "/api/v1/auth/logout", null, it) } }
        clear()
    }

    suspend fun me() = parseMe(JSONObject(call("GET", "/api/v1/courier/me")))
    suspend fun setShift(on: Boolean) =
        parseMe(JSONObject(call("POST", "/api/v1/courier/me/shift", JSONObject().put("onShift", on).toString())))
    suspend fun sendLocation(lat: Double, lng: Double) {
        call("PUT", "/api/v1/courier/me/location", JSONObject().put("latitude", lat).put("longitude", lng).toString())
    }

    suspend fun available() = parseOrders(JSONArray(call("GET", "/api/v1/courier/orders/available")))
    suspend fun active() = parseOrders(JSONArray(call("GET", "/api/v1/courier/orders/active")))
    suspend fun accept(id: String) = parseOrder(JSONObject(call("POST", "/api/v1/courier/orders/$id/accept")))
    suspend fun pickUp(id: String) = parseOrder(JSONObject(call("POST", "/api/v1/courier/orders/$id/pickup")))
    suspend fun deliver(id: String) = parseOrder(JSONObject(call("POST", "/api/v1/courier/orders/$id/deliver")))
    suspend fun release(id: String) { call("POST", "/api/v1/courier/orders/$id/release") }

    suspend fun earnings(period: Period): Earnings {
        val o = JSONObject(call("GET", "/api/v1/courier/earnings?period=${period.key}"))
        return Earnings(
            deliveries = o.optInt("deliveries"),
            deliveryFees = o.optDouble("deliveryFees", 0.0),
            commission = o.optDouble("commission", 0.0),
            payout = o.optDouble("payout", 0.0),
            orders = parseOrders(o.optJSONArray("orders") ?: JSONArray()),
        )
    }

    // ---- plumbing ----

    private fun clear() = prefs.edit().clear().apply()

    private fun saveTokens(o: JSONObject) {
        access = o.getString("accessToken")
        refresh = o.getString("refreshToken")
    }

    private suspend fun call(method: String, path: String, body: String? = null): String {
        val token = access ?: throw ApiException(401, "Сессия истекла. Войдите снова.")
        var (code, text) = raw(method, path, body, token)
        if (code == 401) {
            val fresh = refreshTokens() ?: throw ApiException(401, "Сессия истекла. Войдите снова.")
            val retry = raw(method, path, body, fresh)
            code = retry.first; text = retry.second
        }
        if (code !in 200..299) {
            val message = runCatching { JSONObject(text).optString("message") }.getOrNull()?.takeIf { it.isNotBlank() }
            throw ApiException(code, message ?: "Ошибка сервера ($code)")
        }
        return text
    }

    private suspend fun refreshTokens(): String? = refreshLock.withLock {
        val r = refresh ?: return null
        val (code, text) = raw("POST", "/api/v1/auth/refresh", JSONObject().put("refreshToken", r).toString(), null)
        if (code !in 200..299) {
            clear(); return null
        }
        saveTokens(JSONObject(text))
        access
    }

    private suspend fun raw(method: String, path: String, body: String?, token: String?): Pair<Int, String> =
        withContext(Dispatchers.IO) {
            try {
                val conn = URL(base + path).openConnection() as HttpURLConnection
                conn.requestMethod = method
                conn.connectTimeout = 10_000
                conn.readTimeout = 10_000
                conn.setRequestProperty("Content-Type", "application/json")
                conn.setRequestProperty("Accept", "application/json")
                token?.let { conn.setRequestProperty("Authorization", "Bearer $it") }
                if (body != null) {
                    conn.doOutput = true
                    conn.outputStream.use { it.write(body.toByteArray()) }
                }
                val code = conn.responseCode
                val stream = if (code in 200..299) conn.inputStream else conn.errorStream
                val text = stream?.bufferedReader()?.use { it.readText() } ?: ""
                conn.disconnect()
                code to text
            } catch (e: IOException) {
                throw ApiException(0, "Нет связи с сервером.")
            }
        }

    private fun parseMe(o: JSONObject) = CourierMe(
        fullName = o.str("fullName"), phone = o.str("phone"), email = o.str("email"),
        onShift = o.optBoolean("onShift"), commissionPercent = o.optInt("commissionPercent", 10),
        todayDeliveries = o.optInt("todayDeliveries"), todayEarnings = o.optDouble("todayEarnings", 0.0),
    )

    private fun parseOrders(a: JSONArray) = (0 until a.length()).map { parseOrder(a.getJSONObject(it)) }

    private fun parseOrder(o: JSONObject): CourierOrder {
        val v = o.optJSONObject("venue")
        val items = o.optJSONArray("items") ?: JSONArray()
        return CourierOrder(
            id = o.getString("id"),
            status = o.optString("status"),
            venue = v?.let {
                Venue(it.str("name"), it.str("address"), it.str("phone"), it.dbl("latitude"), it.dbl("longitude"))
            },
            customerName = o.str("customerName"),
            customerPhone = o.str("customerPhone"),
            deliveryAddress = o.str("deliveryAddress"),
            notes = o.str("notes"),
            items = (0 until items.length()).map {
                val i = items.getJSONObject(it); Item(i.optString("name"), i.optInt("quantity", 1))
            },
            totalAmount = o.optDouble("totalAmount", 0.0),
            paymentMethod = o.str("paymentMethod"),
            cashToCollect = o.optDouble("cashToCollect", 0.0),
            deliveryFee = o.optDouble("deliveryFee", 0.0),
            commission = o.optDouble("commission", 0.0),
            payout = o.optDouble("payout", 0.0),
            deliveredAt = o.str("deliveredAt")?.let { runCatching { Instant.parse(it) }.getOrNull() },
        )
    }

    private fun JSONObject.str(key: String): String? = if (isNull(key)) null else optString(key).takeIf { it.isNotEmpty() }
    private fun JSONObject.dbl(key: String): Double? = if (isNull(key) || !has(key)) null else optDouble(key)
}
