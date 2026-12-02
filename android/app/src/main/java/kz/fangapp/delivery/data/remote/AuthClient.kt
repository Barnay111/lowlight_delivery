package kz.fangapp.delivery.data.remote

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.BuildConfig
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Backend auth API (`/api/v1/auth/...` in backend/AuthController).
 * Base URL comes from `api.baseUrl` in local.properties (default: the host machine seen from the emulator).
 */
object AuthClient {
    data class Session(
        val accessToken: String,
        val refreshToken: String,
        val userId: String,
        val email: String?,
        val fullName: String?
    )

    sealed class Result {
        data class Ok(val session: Session) : Result()
        /** Server answered with an error (wrong password, email taken, ...) */
        data class Rejected(val status: Int, val message: String?) : Result()
        /** Server unreachable */
        object Offline : Result()
    }

    private val apiRoot = BuildConfig.API_BASE_URL.trimEnd('/') + "/api/v1"
    private val base = "$apiRoot/auth"

    suspend fun login(email: String, password: String): Result =
        post("login", JSONObject().put("email", email).put("password", password))

    suspend fun register(email: String, password: String, fullName: String, consentVersion: String): Result =
        post("register", JSONObject().put("email", email).put("password", password).put("fullName", fullName)
            .put("consentVersion", consentVersion))

    /** DELETE /profile — the backend scrubs the account's personal data and revokes its sessions.
     *  Returns the HTTP status, or null when the server is unreachable. */
    suspend fun deleteAccount(accessToken: String): Int? = withContext(Dispatchers.IO) {
        try {
            val conn = (URL("$apiRoot/profile").openConnection() as HttpURLConnection).apply {
                requestMethod = "DELETE"
                connectTimeout = 5000
                readTimeout = 8000
                setRequestProperty("Authorization", "Bearer $accessToken")
            }
            try { conn.responseCode } finally { conn.disconnect() }
        } catch (e: IOException) {
            null
        }
    }

    suspend fun google(idToken: String): Result =
        post("google", JSONObject().put("idToken", idToken))

    private suspend fun post(path: String, body: JSONObject): Result = withContext(Dispatchers.IO) {
        val conn = try {
            (URL("$base/$path").openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 5000
                readTimeout = 8000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("Accept", "application/json")
            }
        } catch (e: IOException) {
            return@withContext Result.Offline
        }
        try {
            conn.outputStream.use { it.write(body.toString().toByteArray()) }
            val code = conn.responseCode
            val text = (if (code in 200..299) conn.inputStream else conn.errorStream)
                ?.bufferedReader()?.use { it.readText() }.orEmpty()
            val json = runCatching { JSONObject(text) }.getOrNull()
            if (code !in 200..299 || json == null) {
                return@withContext Result.Rejected(code, json?.optString("message")?.ifEmpty { null })
            }
            val user = json.optJSONObject("user")
            Result.Ok(
                Session(
                    accessToken = json.optString("accessToken"),
                    refreshToken = json.optString("refreshToken"),
                    userId = user?.optString("id").orEmpty(),
                    email = user?.optString("email")?.ifEmpty { null },
                    fullName = user?.optString("fullName")?.ifEmpty { null }
                )
            )
        } catch (e: IOException) {
            Result.Offline
        } finally {
            conn.disconnect()
        }
    }
}
