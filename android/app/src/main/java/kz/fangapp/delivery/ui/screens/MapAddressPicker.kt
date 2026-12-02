package kz.fangapp.delivery.ui.screens

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kz.fangapp.delivery.data.remote.DGISClient
import kz.fangapp.delivery.data.state.LocationManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.*
import org.osmdroid.config.Configuration
import org.osmdroid.events.DelayedMapListener
import org.osmdroid.events.MapListener
import org.osmdroid.events.ScrollEvent
import org.osmdroid.events.ZoomEvent
import org.osmdroid.tileprovider.tilesource.OnlineTileSourceBase
import org.osmdroid.util.GeoPoint
import org.osmdroid.util.MapTileIndex
import org.osmdroid.views.CustomZoomButtonsController
import org.osmdroid.views.MapView
import java.io.File
import java.util.Locale

/** 2GIS raster tiles (HD, 512px images drawn into 256px tiles → sharp on high-density screens) */
class DGISTileSource : OnlineTileSourceBase(
    "2GIS", 2, 19, 256, ".png",
    arrayOf("https://tile0.maps.2gis.com", "https://tile1.maps.2gis.com", "https://tile2.maps.2gis.com", "https://tile3.maps.2gis.com"),
    "© 2GIS"
) {
    override fun getTileURLString(pMapTileIndex: Long): String {
        val x = MapTileIndex.getX(pMapTileIndex)
        val y = MapTileIndex.getY(pMapTileIndex)
        val z = MapTileIndex.getZoom(pMapTileIndex)
        return "https://tile${(x + y) % 4}.maps.2gis.com/tiles?x=$x&y=$y&z=$z&v=1&ts=online_hd"
    }
}

private fun configureOsmdroid(context: Context) {
    val conf = Configuration.getInstance()
    conf.userAgentValue = context.packageName
    // Keep the tile cache inside the app's own storage (no storage permission needed)
    val base = File(context.cacheDir, "osmdroid")
    conf.osmdroidBasePath = base
    conf.osmdroidTileCache = File(base, "tiles")
}

private fun hasLocationPermission(context: Context) =
    ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

@SuppressLint("MissingPermission")
private fun currentLocation(context: Context, onResult: (Location?) -> Unit) {
    val lm = context.getSystemService(Context.LOCATION_SERVICE) as android.location.LocationManager
    val providers = listOf(android.location.LocationManager.GPS_PROVIDER, android.location.LocationManager.NETWORK_PROVIDER)
        .filter { runCatching { lm.isProviderEnabled(it) }.getOrDefault(false) }
    val last = providers.mapNotNull { runCatching { lm.getLastKnownLocation(it) }.getOrNull() }.maxByOrNull { it.time }
    if (last != null || providers.isEmpty()) {
        onResult(last)
        return
    }
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        lm.getCurrentLocation(providers.first(), null, ContextCompat.getMainExecutor(context)) { onResult(it) }
    } else {
        @Suppress("DEPRECATION")
        lm.requestSingleUpdate(providers.first(), { onResult(it) }, android.os.Looper.getMainLooper())
    }
}

/** Address of a point: 2GIS first, Android Geocoder as fallback */
private suspend fun resolveAddress(context: Context, lat: Double, lon: Double): String? {
    DGISClient.reverse(lat, lon)?.let { return it }
    return withContext(Dispatchers.IO) {
        runCatching {
            @Suppress("DEPRECATION")
            Geocoder(context, Locale("ru", "KZ")).getFromLocation(lat, lon, 1)?.firstOrNull()?.let { a ->
                listOfNotNull(a.locality, a.thoroughfare, a.subThoroughfare).joinToString(", ").ifEmpty { null }
            }
        }.getOrNull()
    }
}

@Composable
fun MapAddressPicker(onCancel: () -> Unit, onConfirmed: () -> Unit) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val scope = rememberCoroutineScope()
    val focusManager = LocalFocusManager.current

    var center by remember { mutableStateOf(GeoPoint(LocationManager.latitude.value, LocationManager.longitude.value)) }
    var isMoving by remember { mutableStateOf(false) }
    var isResolving by remember { mutableStateOf(true) }
    var address by remember { mutableStateOf("") }
    var locationError by remember { mutableStateOf<String?>(null) } // localization key
    var resolveJob by remember { mutableStateOf<Job?>(null) }

    var searchText by remember { mutableStateOf("") }
    var searchResults by remember { mutableStateOf<List<DGISClient.Place>>(emptyList()) }
    var isSearching by remember { mutableStateOf(false) }
    var searchJob by remember { mutableStateOf<Job?>(null) }

    val mapView = remember {
        configureOsmdroid(context)
        MapView(context).apply {
            setTileSource(DGISTileSource())
            setMultiTouchControls(true)
            isTilesScaledToDpi = true
            zoomController.setVisibility(CustomZoomButtonsController.Visibility.NEVER)
            minZoomLevel = 3.0
            maxZoomLevel = 19.0
            isHorizontalMapRepetitionEnabled = false
            isVerticalMapRepetitionEnabled = false
            controller.setZoom(17.0)
            controller.setCenter(center)
        }
    }

    fun resolve(point: GeoPoint) {
        resolveJob?.cancel()
        isResolving = true
        resolveJob = scope.launch {
            val result = resolveAddress(context, point.latitude, point.longitude)
            address = result.orEmpty()
            isResolving = false
        }
    }

    fun moveTo(lat: Double, lon: Double, zoom: Double = 17.5) {
        mapView.controller.animateTo(GeoPoint(lat, lon), zoom, 600L)
    }

    fun locate() {
        currentLocation(context) { loc ->
            if (loc != null) { locationError = null; moveTo(loc.latitude, loc.longitude) }
            else locationError = "location_unavailable"
        }
    }

    val permissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { granted ->
        if (granted.values.any { it }) {
            locate()
        } else {
            locationError = "location_denied"
        }
    }

    DisposableEffect(mapView) {
        // Immediate listener: the pin lifts while the map moves
        mapView.addMapListener(object : MapListener {
            override fun onScroll(event: ScrollEvent?): Boolean { isMoving = true; return false }
            override fun onZoom(event: ZoomEvent?): Boolean { isMoving = true; return false }
        })
        // Delayed listener: fires once the map has stopped → resolve the address
        mapView.addMapListener(DelayedMapListener(object : MapListener {
            override fun onScroll(event: ScrollEvent?): Boolean = settle()
            override fun onZoom(event: ZoomEvent?): Boolean = settle()
            private fun settle(): Boolean {
                isMoving = false
                val c = mapView.mapCenter
                val p = GeoPoint(c.latitude, c.longitude)
                if (p.distanceToAsDouble(center) > 3 || address.isEmpty()) {
                    center = p
                    resolve(p)
                }
                return false
            }
        }, 450))

        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_RESUME -> mapView.onResume()
                Lifecycle.Event.ON_PAUSE -> mapView.onPause()
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        mapView.onResume()
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
            mapView.onPause()
            mapView.onDetach()
        }
    }

    LaunchedEffect(Unit) {
        if (!LocationManager.hasCoordinates.value) {
            // Centre the map on the current text address first
            DGISClient.geocode(LocationManager.selectedAddress.value)?.let { (lat, lon) ->
                center = GeoPoint(lat, lon)
                mapView.controller.setCenter(center)
            }
        }
        resolve(center)
    }

    fun runSearch(text: String) {
        searchJob?.cancel()
        if (text.trim().length < 2) {
            searchResults = emptyList()
            isSearching = false
            return
        }
        isSearching = true
        searchJob = scope.launch {
            delay(300)
            val places = DGISClient.search(text, center.latitude, center.longitude)
            searchResults = places
            isSearching = false
        }
    }

    val pinLift by animateDpAsState(if (isMoving) 14.dp else 0.dp, label = "pin")
    val canConfirm = !isMoving && !isResolving && address.isNotEmpty()

    Column(modifier = Modifier.fillMaxSize().background(CardWhite)) {
        // Top bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .height(52.dp)
                .padding(horizontal = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            TextButton(onClick = onCancel) {
                Text(tr("cancel"), color = TextDark, fontSize = 15.sp, maxLines = 1)
            }
            Text(
                text = tr("map_title"),
                fontSize = 17.sp,
                fontWeight = FontWeight.SemiBold,
                color = TextDark,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                modifier = Modifier.weight(1f)
            )
            Spacer(modifier = Modifier.width(72.dp))
        }

        Box(modifier = Modifier.weight(1f).fillMaxWidth().clipToBounds()) {
            AndroidView(factory = { mapView }, modifier = Modifier.fillMaxSize())

            // Centre pin (its tip marks the point)
            Icon(
                Icons.Default.LocationOn,
                contentDescription = null,
                tint = PrimaryOrange,
                modifier = Modifier
                    .align(Alignment.Center)
                    .offset(y = (-24).dp - pinLift)
                    .size(48.dp)
            )
            Box(
                modifier = Modifier
                    .align(Alignment.Center)
                    .size(if (isMoving) 6.dp else 8.dp)
                    .clip(CircleShape)
                    .background(Color.Black.copy(alpha = 0.35f))
            )

            // Attribution + my-location button
            Row(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
                    .padding(start = 12.dp, end = 16.dp, bottom = 12.dp),
                verticalAlignment = Alignment.Bottom
            ) {
                Text(
                    text = tr("map_attribution"),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Medium,
                    color = TextDark.copy(alpha = 0.75f),
                    modifier = Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(Color.White.copy(alpha = 0.8f))
                        .padding(horizontal = 6.dp, vertical = 2.dp)
                )
                Spacer(modifier = Modifier.weight(1f))
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .shadow(6.dp, CircleShape)
                        .clip(CircleShape)
                        .background(Color.White)
                        .clickable {
                            if (hasLocationPermission(context)) {
                                locate()
                            } else {
                                permissionLauncher.launch(
                                    arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
                                )
                            }
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.MyLocation, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(22.dp))
                }
            }

            // 2GIS address search
            Column(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(horizontal = 16.dp, vertical = 8.dp)
                    .fillMaxWidth()
                    .shadow(8.dp, RoundedCornerShape(16.dp))
                    .clip(RoundedCornerShape(16.dp))
                    .background(CardWhite)
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Default.Search, contentDescription = null, tint = TextMuted, modifier = Modifier.size(20.dp))
                    Spacer(modifier = Modifier.width(10.dp))
                    BasicTextField(
                        value = searchText,
                        onValueChange = {
                            searchText = it
                            runSearch(it)
                        },
                        singleLine = true,
                        textStyle = TextStyle(fontSize = 15.sp, color = TextDark),
                        modifier = Modifier.weight(1f),
                        decorationBox = { inner ->
                            if (searchText.isEmpty()) Text(tr("map_search_placeholder"), fontSize = 15.sp, color = TextGray)
                            inner()
                        }
                    )
                    if (isSearching) {
                        CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = PrimaryOrange)
                    } else if (searchText.isNotEmpty()) {
                        Icon(
                            Icons.Default.Cancel,
                            contentDescription = null,
                            tint = TextMuted,
                            modifier = Modifier.size(20.dp).clickable {
                                searchText = ""
                                searchResults = emptyList()
                            }
                        )
                    }
                }
                if (searchResults.isNotEmpty()) {
                    HorizontalDivider(color = DividerGray)
                    LazyColumn(modifier = Modifier.heightIn(max = 280.dp)) {
                        items(searchResults) { place ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable {
                                        focusManager.clearFocus()
                                        searchText = ""
                                        searchResults = emptyList()
                                        moveTo(place.lat, place.lon)
                                    }
                                    .padding(horizontal = 14.dp, vertical = 10.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Default.Place, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(22.dp))
                                Spacer(modifier = Modifier.width(12.dp))
                                Column {
                                    Text(
                                        text = place.title,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = TextDark,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    if (place.subtitle.isNotEmpty()) {
                                        Text(text = place.subtitle, fontSize = 12.sp, color = TextGray, maxLines = 1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom card with the resolved address
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(CardWhite)
                .navigationBarsPadding()
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.Top) {
                Box(
                    modifier = Modifier.size(36.dp).clip(CircleShape).background(PrimaryOrangeLight),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.Place, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(20.dp))
                }
                Spacer(modifier = Modifier.width(12.dp))
                Column {
                    when {
                        isMoving || isResolving ->
                            Text(tr("locating_address"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextGray)
                        address.isEmpty() ->
                            Text(tr("address_not_found_short"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = PrimaryOrange)
                        else ->
                            Text(address, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextDark, maxLines = 2)
                    }
                    Spacer(modifier = Modifier.height(3.dp))
                    Text(
                        text = locationError?.let { tr(it) } ?: tr("move_map_hint"),
                        fontSize = 12.sp,
                        color = TextGray
                    )
                }
            }
            Button(
                onClick = {
                    LocationManager.selectPicked(address, center.latitude, center.longitude)
                    onConfirmed()
                },
                enabled = canConfirm,
                modifier = Modifier.fillMaxWidth().height(52.dp),
                shape = CircleShape,
                colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange, disabledContainerColor = TextMuted)
            ) {
                Text(tr("confirm_address"), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
            }
        }
    }
}
