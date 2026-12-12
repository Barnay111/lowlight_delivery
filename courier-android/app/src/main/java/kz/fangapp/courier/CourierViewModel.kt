package kz.fangapp.courier

import android.annotation.SuppressLint
import android.app.Application
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Looper
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * Session, shift, open offers and the courier's own orders. Polls every 8 s while on shift
 * or carrying an order, and chimes when a new offer appears.
 */
class CourierViewModel(app: Application) : AndroidViewModel(app) {
    val api = Api(app)
    val chime = Chime(app)
    private val location = LocationReporter(app) { lat, lng ->
        if (me?.onShift == true) viewModelScope.launch { runCatching { api.sendLocation(lat, lng) } }
    }

    var signedIn by mutableStateOf(api.hasSession); private set
    var me by mutableStateOf<CourierMe?>(null); private set
    var available by mutableStateOf<List<CourierOrder>>(emptyList()); private set
    var active by mutableStateOf<List<CourierOrder>>(emptyList()); private set
    var busy by mutableStateOf<Set<String>>(emptySet()); private set
    var error by mutableStateOf<String?>(null)
    var lastDelivered by mutableStateOf<CourierOrder?>(null)
    /** Set when the shift starts so the activity can ask for location permission. */
    var wantsLocation by mutableStateOf(false)

    val onShift: Boolean get() = me?.onShift == true

    private var pollJob: Job? = null
    private val seenOffers = mutableSetOf<String>()

    suspend fun signIn(email: String, password: String) {
        api.login(email, password)
        signedIn = true
        start()
    }

    fun signOut() = viewModelScope.launch {
        runCatching { api.setShift(false) }
        api.logout()
        stop()
        me = null; available = emptyList(); active = emptyList(); seenOffers.clear()
        signedIn = false
    }

    fun start() {
        if (!signedIn || pollJob != null) return
        pollJob = viewModelScope.launch {
            refresh()
            while (isActive) {
                delay(8_000)
                if (onShift || active.isNotEmpty()) refresh(silent = true)
            }
        }
    }

    fun stop() {
        pollJob?.cancel(); pollJob = null
        location.stop()
    }

    suspend fun refresh(silent: Boolean = false) {
        try {
            val meCall = viewModelScope.async { api.me() }
            val activeCall = viewModelScope.async { api.active() }
            val availableCall = viewModelScope.async { api.available() }
            val newMe = meCall.await()
            val newActive = activeCall.await()
            val newAvailable = availableCall.await()
            me = newMe
            active = newActive
            val fresh = newAvailable.any { it.id !in seenOffers }
            if ((seenOffers.isNotEmpty() || available.isNotEmpty()) && fresh && newMe.onShift) chime.play()
            seenOffers += newAvailable.map { it.id }
            available = newAvailable
            if (newMe.onShift) {
                if (!location.start()) wantsLocation = true
            } else {
                location.stop()
            }
            error = null
        } catch (e: ApiException) {
            if (e.code == 401) { stop(); signedIn = false; return }
            if (!silent) error = e.message
        }
    }

    fun locationPermissionResult() {
        wantsLocation = false
        if (onShift) location.start()
    }

    fun toggleShift() = viewModelScope.launch {
        try {
            me = api.setShift(!onShift)
            seenOffers.clear()
            refresh()
        } catch (e: ApiException) {
            error = e.message
        }
    }

    fun accept(o: CourierOrder) = act(o) { api.accept(o.id) }
    fun pickUp(o: CourierOrder) = act(o) { api.pickUp(o.id) }
    fun deliver(o: CourierOrder) = act(o) { lastDelivered = api.deliver(o.id) }
    fun release(o: CourierOrder) = act(o) { api.release(o.id) }

    private fun act(o: CourierOrder, action: suspend () -> Unit) = viewModelScope.launch {
        busy = busy + o.id
        try {
            action()
        } catch (e: ApiException) {
            error = e.message
        } finally {
            busy = busy - o.id
        }
        refresh(silent = true)
    }

    override fun onCleared() {
        stop()
    }
}

/** Sends the courier's position while on shift, at most every 30 s (platform LocationManager, no Play Services). */
class LocationReporter(
    private val context: Context,
    private val onUpdate: (Double, Double) -> Unit,
) : LocationListener {
    private val manager = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private var running = false
    private var lastSent = 0L

    /** Returns false when permission is missing (the caller asks for it). */
    @SuppressLint("MissingPermission")
    fun start(): Boolean {
        if (running) return true
        val granted = ContextCompat.checkSelfPermission(context, android.Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(context, android.Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) return false
        running = true
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            if (manager.allProviders.contains(provider)) {
                manager.requestLocationUpdates(provider, 30_000L, 30f, this, Looper.getMainLooper())
            }
        }
        return true
    }

    fun stop() {
        if (!running) return
        running = false
        manager.removeUpdates(this)
    }

    override fun onLocationChanged(location: Location) {
        val now = System.currentTimeMillis()
        if (now - lastSent < 30_000) return
        lastSent = now
        onUpdate(location.latitude, location.longitude)
    }

    @Deprecated("Required on API < 29")
    override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}
}
