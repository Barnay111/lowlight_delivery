package kz.fangapp.delivery.data.state

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kz.fangapp.delivery.data.remote.AuthClient
import org.json.JSONObject
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

data class AppUser(
    val id: String,
    val name: String,
    val email: String?,
    val phone: String?,
    val provider: Provider
) {
    enum class Provider { EMAIL, PHONE, GOOGLE, APPLE }
}

/**
 * Login session.
 *  - Email + password: goes to the backend (/auth/login, /auth/register).
 *  - Phone + password: the backend only has phone OTP, so accounts live on the device for now.
 *  - If the backend is unreachable, email accounts fall back to the same on-device store,
 *    so the app is usable without a running server. Passwords are stored only as PBKDF2 hashes.
 */
object AuthManager {
    var user by mutableStateOf<AppUser?>(null)
        private set

    private lateinit var prefs: SharedPreferences
    private lateinit var accounts: SharedPreferences

    fun init(context: Context) {
        prefs = context.getSharedPreferences("auth_session", Context.MODE_PRIVATE)
        accounts = context.getSharedPreferences("auth_local_accounts", Context.MODE_PRIVATE)
        user = prefs.getString("user", null)?.let { runCatching { decodeUser(JSONObject(it)) }.getOrNull() }
    }

    /** Returns null on success, otherwise a localization key for the error. */
    suspend fun signIn(identifier: String, password: String, isPhone: Boolean): String? {
        if (!isPhone) {
            when (val r = AuthClient.login(identifier, password)) {
                is AuthClient.Result.Ok -> return finish(r.session, AppUser.Provider.EMAIL, null)
                is AuthClient.Result.Rejected -> return if (r.status in 400..499) "auth_err_wrong" else "auth_err_server"
                AuthClient.Result.Offline -> Unit // fall through to the device store
            }
        }
        val acc = accounts.getString(identifier, null)?.let { JSONObject(it) } ?: return "auth_err_wrong"
        if (!verify(password, acc.getString("salt"), acc.getString("hash"))) return "auth_err_wrong"
        setUser(
            AppUser(
                id = "local-" + sha(identifier),
                name = acc.optString("name"),
                email = if (isPhone) null else identifier,
                phone = if (isPhone) identifier else null,
                provider = if (isPhone) AppUser.Provider.PHONE else AppUser.Provider.EMAIL
            ), null, null
        )
        return null
    }

    suspend fun signUp(identifier: String, password: String, isPhone: Boolean): String? {
        // The form has no name field; the backend requires fullName, so use the email's local part
        val name = if (isPhone) "" else identifier.substringBefore("@")
        if (!isPhone) {
            when (val r = AuthClient.register(identifier, password, name, LegalDocs.VERSION)) {
                is AuthClient.Result.Ok -> return finish(r.session, AppUser.Provider.EMAIL, name)
                is AuthClient.Result.Rejected -> return if (r.status == 409) "auth_err_exists" else if (r.status in 400..499) "auth_err_wrong_data" else "auth_err_server"
                AuthClient.Result.Offline -> Unit
            }
        }
        if (accounts.contains(identifier)) return "auth_err_exists"
        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
        accounts.edit().putString(
            identifier,
            JSONObject()
                .put("name", "")
                .put("salt", b64(salt))
                .put("hash", b64(pbkdf2(password, salt)))
                .toString()
        ).apply()
        return signIn(identifier, password, isPhone)
    }

    /** Google ID token from Credential Manager. */
    suspend fun signInWithGoogle(idToken: String, email: String?, name: String?): String? =
        when (val r = AuthClient.google(idToken)) {
            is AuthClient.Result.Ok -> finish(r.session, AppUser.Provider.GOOGLE, name)
            is AuthClient.Result.Rejected -> "auth_err_server"
            AuthClient.Result.Offline -> {
                // Token was issued by Google on this device; without the server keep a local session
                setUser(AppUser("google-" + sha(email ?: idToken), name ?: email.orEmpty(), email, null, AppUser.Provider.GOOGLE), null, null)
                null
            }
        }

    /** Deletes the account (server first, then this device) and signs out.
     *  Returns null on success, otherwise a localization key. */
    suspend fun deleteAccount(): String? {
        val u = user ?: return null
        val token = prefs.getString("access_token", null)
        if (token != null) {
            when (AuthClient.deleteAccount(token)) {
                in 200..299 -> Unit
                null -> return "delete_account_failed" // server unreachable: don't pretend it's gone
                else -> return "delete_account_failed"
            }
        }
        // Accounts that only exist on this device
        (u.email ?: u.phone)?.let { accounts.edit().remove(it).apply() }
        SavedCardsManager.clearAll()
        logout()
        return null
    }

    /** Backend session token, null for offline accounts */
    val accessToken: String?
        get() = if (::prefs.isInitialized) prefs.getString("access_token", null) else null

    fun logout() {
        prefs.edit().clear().apply()
        LoyaltyManager.reset()
        user = null
    }

    private fun finish(s: AuthClient.Session, provider: AppUser.Provider, fallbackName: String?): String? {
        setUser(
            AppUser(s.userId, s.fullName ?: fallbackName ?: s.email.orEmpty(), s.email, null, provider),
            s.accessToken, s.refreshToken
        )
        return null
    }

    private fun setUser(u: AppUser, access: String?, refresh: String?) {
        prefs.edit()
            .putString("user", encodeUser(u).toString())
            .putString("access_token", access)
            .putString("refresh_token", refresh)
            .apply()
        user = u
    }

    private fun encodeUser(u: AppUser) = JSONObject()
        .put("id", u.id).put("name", u.name)
        .put("email", u.email ?: JSONObject.NULL).put("phone", u.phone ?: JSONObject.NULL)
        .put("provider", u.provider.name)

    private fun decodeUser(j: JSONObject) = AppUser(
        id = j.getString("id"),
        name = j.optString("name"),
        email = j.optString("email").takeIf { !j.isNull("email") && it.isNotEmpty() },
        phone = j.optString("phone").takeIf { !j.isNull("phone") && it.isNotEmpty() },
        provider = AppUser.Provider.valueOf(j.getString("provider"))
    )

    private fun pbkdf2(password: String, salt: ByteArray): ByteArray =
        SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1")
            .generateSecret(PBEKeySpec(password.toCharArray(), salt, 10_000, 256)).encoded

    private fun verify(password: String, salt: String, hash: String): Boolean =
        MessageDigest.isEqual(pbkdf2(password, unb64(salt)), unb64(hash))

    private fun sha(s: String) = MessageDigest.getInstance("SHA-256").digest(s.toByteArray())
        .take(8).joinToString("") { "%02x".format(it) }

    private fun b64(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP)
    private fun unb64(s: String) = Base64.decode(s, Base64.NO_WRAP)
}
