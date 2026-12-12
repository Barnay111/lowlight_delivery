package kz.fangapp.courier

import android.Manifest
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.DirectionsBike
import androidx.compose.material.icons.filled.Payments
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    private val vm: CourierViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Debug testing aid: `adb shell am start -n kz.fangapp.courier/.MainActivity
        //   -e courierEmail <email> -e courierPassword <password> --ei courierTab 1`
        val startTab = if (BuildConfig.DEBUG) intent.getIntExtra("courierTab", 0) else 0
        if (BuildConfig.DEBUG && savedInstanceState == null) {
            val email = intent.getStringExtra("courierEmail")
            val password = intent.getStringExtra("courierPassword")
            if (email != null && password != null && !vm.signedIn) {
                lifecycleScope.launch { runCatching { vm.signIn(email, password) } }
            }
        }

        setContent {
            MaterialTheme(colorScheme = lightColorScheme(primary = C.primary, background = C.background, surface = C.card)) {
                if (vm.signedIn) CourierApp(vm, startTab) else LoginScreen(vm)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        vm.start()
    }

    override fun onStop() {
        super.onStop()
        // Keep polling only while the app is visible (no background service in this version).
        vm.stop()
    }
}

private data class Tab(val title: String, val icon: ImageVector)

@Composable
fun CourierApp(vm: CourierViewModel, startTab: Int) {
    var tab by rememberSaveable { mutableIntStateOf(startTab.coerceIn(0, 2)) }
    val tabs = listOf(
        Tab("Заказы", Icons.Filled.DirectionsBike),
        Tab("Заработок", Icons.Filled.Payments),
        Tab("Профиль", Icons.Filled.AccountCircle),
    )

    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        vm.locationPermissionResult()
    }
    LaunchedEffect(vm.wantsLocation) {
        if (vm.wantsLocation) {
            permission.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        }
    }
    DisposableEffect(Unit) { vm.start(); onDispose { } }

    Scaffold(
        containerColor = C.background,
        bottomBar = {
            NavigationBar(containerColor = C.card) {
                tabs.forEachIndexed { index, t ->
                    NavigationBarItem(
                        selected = tab == index,
                        onClick = { tab = index },
                        label = { Text(t.title) },
                        icon = {
                            val count = if (index == 0 && vm.onShift) vm.available.size else 0
                            BadgedBox(badge = { if (count > 0) Badge { Text("$count") } }) { Icon(t.icon, null) }
                        },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = C.primary, selectedTextColor = C.primary, indicatorColor = C.primaryLight,
                        ),
                    )
                }
            }
        },
    ) { padding ->
        Box(Modifier.padding(padding)) {
            when (tab) {
                0 -> OrdersScreen(vm)
                1 -> EarningsScreen(vm)
                else -> ProfileScreen(vm)
            }
        }
    }

    vm.error?.let { message ->
        AlertDialog(
            onDismissRequest = { vm.error = null },
            title = { Text("Не получилось") },
            text = { Text(message) },
            confirmButton = { TextButton(onClick = { vm.error = null }) { Text("OK") } },
        )
    }
    vm.lastDelivered?.let { DeliveredDialog(it) { vm.lastDelivered = null } }
}
