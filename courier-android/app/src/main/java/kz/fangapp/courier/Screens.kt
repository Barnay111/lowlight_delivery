package kz.fangapp.courier

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DirectionsBike
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Map
import androidx.compose.material.icons.filled.NotificationsNone
import androidx.compose.material.icons.filled.Payments
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Storefront
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.outlined.Bedtime
import androidx.compose.material.icons.outlined.Chat
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.text.NumberFormat
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

// ---------- Theme ----------

object C {
    val primary = Color(0xFFFF5A1F)
    val primaryLight = Color(0xFFFFF2EC)
    val background = Color(0xFFF8F9FA)
    val card = Color.White
    val text = Color(0xFF1A1A1A)
    val textSecondary = Color(0xFF8E8E93)
    val divider = Color(0xFFEEEEEE)
    val green = Color(0xFF10B981)
    val blue = Color(0xFF3B82F6)
    val amber = Color(0xFFF59E0B)
    val red = Color(0xFFEF4444)
}

private val stepColor = mapOf(
    CourierOrder.Step.COOKING to C.amber,
    CourierOrder.Step.READY to C.green,
    CourierOrder.Step.TO_CLIENT to C.blue,
    CourierOrder.Step.DONE to C.textSecondary,
    CourierOrder.Step.CANCELLED to C.red,
)

fun tenge(amount: Double): String {
    val f = NumberFormat.getIntegerInstance(Locale("ru", "RU"))
    return f.format(Math.round(amount)) + " ₸"
}

fun plural(n: Int, one: String, few: String, many: String): String {
    val m10 = n % 10; val m100 = n % 100
    val w = if (m10 == 1 && m100 != 11) one else if (m10 in 2..4 && m100 !in 12..14) few else many
    return "$n $w"
}

@Composable
private fun BigButton(
    text: String, color: Color = C.primary, textColor: Color = Color.White,
    enabled: Boolean = true, loading: Boolean = false, onClick: () -> Unit,
) {
    Button(
        onClick = onClick, enabled = enabled && !loading,
        modifier = Modifier.fillMaxWidth().height(54.dp),
        shape = RoundedCornerShape(14.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = color, contentColor = textColor,
            disabledContainerColor = color.copy(alpha = 0.5f), disabledContentColor = textColor,
        ),
    ) {
        if (loading) CircularProgressIndicator(color = textColor, strokeWidth = 2.dp, modifier = Modifier.size(22.dp))
        else Text(text, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun Card(modifier: Modifier = Modifier, border: Color? = null, content: @Composable () -> Unit) {
    var m = modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(C.card)
    if (border != null) m = m.border(2.dp, border, RoundedCornerShape(18.dp))
    Column(m.padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) { content() }
}

@Composable
private fun Tag(text: String, color: Color) {
    Text(
        text, color = color, fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
        modifier = Modifier.clip(CircleShape).background(color.copy(alpha = 0.12f)).padding(horizontal = 10.dp, vertical = 5.dp),
    )
}

// ---------- Login ----------

@Composable
fun LoginScreen(vm: CourierViewModel) {
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var loading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()

    Column(
        Modifier.fillMaxSize().background(C.background).verticalScroll(rememberScrollState()).padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Spacer(Modifier.height(64.dp))
        Box(Modifier.size(84.dp).clip(RoundedCornerShape(24.dp)).background(C.primary), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.DirectionsBike, null, tint = Color.White, modifier = Modifier.size(44.dp))
        }
        Spacer(Modifier.height(16.dp))
        Text("Lowlight Courier", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = C.text)
        Text(
            "Приложение для курьеров: берите заказы\nрядом и следите за заработком",
            fontSize = 15.sp, color = C.textSecondary, textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(32.dp))
        OutlinedTextField(
            email, { email = it }, label = { Text("Почта") }, singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email), modifier = Modifier.fillMaxWidth(),
        )
        Spacer(Modifier.height(12.dp))
        OutlinedTextField(
            password, { password = it }, label = { Text("Пароль") }, singleLine = true,
            visualTransformation = PasswordVisualTransformation(),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password), modifier = Modifier.fillMaxWidth(),
        )
        error?.let {
            Spacer(Modifier.height(10.dp))
            Text(it, color = C.red, fontSize = 14.sp)
        }
        Spacer(Modifier.height(20.dp))
        BigButton("Войти", enabled = email.isNotBlank() && password.isNotBlank(), loading = loading) {
            scope.launch {
                loading = true; error = null
                try { vm.signIn(email.trim(), password) } catch (e: ApiException) { error = e.message }
                loading = false
            }
        }
        Spacer(Modifier.height(20.dp))
        Text(
            "Аккаунт курьера выдаёт команда Lowlight после проверки документов.",
            fontSize = 13.sp, color = C.textSecondary, textAlign = TextAlign.Center,
        )
    }
}

// ---------- Orders ----------

@Composable
fun OrdersScreen(vm: CourierViewModel) {
    LazyColumn(
        Modifier.fillMaxSize().background(C.background),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        item { ShiftCard(vm) }
        if (vm.active.isNotEmpty()) {
            item { SectionTitle("Мои заказы") }
            items(vm.active, key = { "a" + it.id }) { ActiveOrderCard(vm, it) }
        }
        if (vm.onShift) {
            item { SectionTitle(if (vm.available.isEmpty()) "Новых заказов пока нет" else "Новые заказы") }
            if (vm.available.isEmpty()) {
                item { EmptyState(Icons.Filled.NotificationsNone, "Когда заведение примет заказ на доставку,\nон появится здесь и прозвучит сигнал.") }
            }
            items(vm.available, key = { "o" + it.id }) { OfferCard(vm, it) }
        } else if (vm.active.isEmpty()) {
            item { EmptyState(Icons.Outlined.Bedtime, "Вы не на смене.\nНачните смену, чтобы получать заказы.") }
        }
    }
}

@Composable
private fun SectionTitle(text: String) {
    Text(text, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = C.text, modifier = Modifier.padding(top = 4.dp))
}

@Composable
private fun EmptyState(icon: ImageVector, text: String) {
    Column(Modifier.fillMaxWidth().padding(vertical = 40.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(icon, null, tint = C.textSecondary.copy(alpha = 0.6f), modifier = Modifier.size(40.dp))
        Spacer(Modifier.height(10.dp))
        Text(text, fontSize = 15.sp, color = C.textSecondary, textAlign = TextAlign.Center)
    }
}

@Composable
private fun ShiftCard(vm: CourierViewModel) {
    val on = vm.onShift
    val me = vm.me
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(if (on) C.green else C.card).padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(if (on) "Вы на смене" else "Вы не на смене", fontSize = 20.sp, fontWeight = FontWeight.Bold,
                    color = if (on) Color.White else C.text)
                Text(
                    "Сегодня: ${plural(me?.todayDeliveries ?: 0, "доставка", "доставки", "доставок")} · ${tenge(me?.todayEarnings ?: 0.0)}",
                    fontSize = 14.sp, color = if (on) Color.White.copy(alpha = 0.85f) else C.textSecondary,
                )
            }
            Box(Modifier.size(12.dp).clip(CircleShape).background(if (on) Color.White else C.textSecondary.copy(alpha = 0.4f)))
        }
        BigButton(
            if (on) "Закончить смену" else "Начать смену",
            color = if (on) Color.White.copy(alpha = 0.22f) else C.green,
            enabled = me != null,
        ) { vm.toggleShift() }
    }
}

@Composable
private fun OfferCard(vm: CourierViewModel, order: CourierOrder) {
    Card {
        Row(verticalAlignment = Alignment.Bottom) {
            Text("+${tenge(order.payout)}", fontSize = 26.sp, fontWeight = FontWeight.ExtraBold, color = C.green, modifier = Modifier.weight(1f))
            Text(order.shortNumber, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = C.textSecondary)
        }
        Route(order, compact = true)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Tag("${order.itemsCount} шт.", C.textSecondary)
            if (order.cashToCollect > 0) Tag("Наличные ${tenge(order.cashToCollect)}", C.amber)
            else Tag("Оплачено онлайн", C.blue)
            if (order.step == CourierOrder.Step.READY) Tag("Уже готов", C.green)
        }
        BigButton("Взять заказ", loading = order.id in vm.busy) { vm.accept(order) }
    }
}

@Composable
private fun ActiveOrderCard(vm: CourierViewModel, order: CourierOrder) {
    val color = stepColor.getValue(order.step)
    val busy = order.id in vm.busy
    var confirmDeliver by remember { mutableStateOf(false) }
    var confirmRelease by remember { mutableStateOf(false) }

    Card(border = color) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(order.shortNumber, fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, color = C.text)
            Spacer(Modifier.width(8.dp))
            Text(
                order.step.title, color = color, fontSize = 12.sp, fontWeight = FontWeight.Bold,
                modifier = Modifier.clip(CircleShape).background(color.copy(alpha = 0.12f)).padding(horizontal = 8.dp, vertical = 3.dp),
            )
            Spacer(Modifier.weight(1f))
            Text("+${tenge(order.payout)}", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = C.green)
        }
        Route(order, compact = false)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            order.items.forEach { Text("${it.quantity} × ${it.name}", fontSize = 15.sp, color = C.text) }
        }
        order.notes?.takeIf { it.isNotBlank() }?.let {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(Color(0xFFFFF8E1)).padding(10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Outlined.Chat, null, tint = C.text, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(it, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = C.text)
            }
        }
        if (order.cashToCollect > 0) {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(C.amber.copy(alpha = 0.14f)).padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Filled.Payments, null, tint = C.text, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text("Взять с клиента наличными", fontSize = 15.sp, color = C.text, modifier = Modifier.weight(1f))
                Text(tenge(order.cashToCollect), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = C.text)
            }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.Verified, null, tint = C.blue, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Заказ оплачен онлайн — деньги брать не нужно", fontSize = 14.sp, color = C.blue)
            }
        }

        when (order.step) {
            CourierOrder.Step.COOKING, CourierOrder.Step.READY -> {
                val ready = order.step == CourierOrder.Step.READY
                BigButton(
                    "Забрал заказ", color = if (ready) C.green else Color(0xFFF2F3F5),
                    textColor = if (ready) Color.White else C.textSecondary, loading = busy,
                ) { vm.pickUp(order) }
                if (!ready) {
                    Text("Заведение ещё готовит. Кнопка станет зелёной, когда заказ будет готов.",
                        fontSize = 13.sp, color = C.textSecondary)
                }
                Text(
                    "Отказаться от заказа", color = C.red, fontSize = 14.sp, textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth().clickable(enabled = !busy) { confirmRelease = true }.padding(4.dp),
                )
            }
            CourierOrder.Step.TO_CLIENT -> BigButton("Доставил", color = C.blue, loading = busy) { confirmDeliver = true }
            else -> {}
        }
    }

    if (confirmDeliver) {
        AlertDialog(
            onDismissRequest = { confirmDeliver = false },
            title = { Text("Заказ передан клиенту?") },
            text = {
                Text(if (order.cashToCollect > 0) "Убедитесь, что получили ${tenge(order.cashToCollect)} наличными." else "Заказ оплачен онлайн.")
            },
            confirmButton = { TextButton(onClick = { confirmDeliver = false; vm.deliver(order) }) { Text("Да, доставил") } },
            dismissButton = { TextButton(onClick = { confirmDeliver = false }) { Text("Отмена") } },
        )
    }
    if (confirmRelease) {
        AlertDialog(
            onDismissRequest = { confirmRelease = false },
            title = { Text("Отказаться от заказа?") },
            text = { Text("Заказ вернётся в общий список, его возьмёт другой курьер.") },
            confirmButton = {
                TextButton(onClick = { confirmRelease = false; vm.release(order) }) { Text("Отказаться", color = C.red) }
            },
            dismissButton = { TextButton(onClick = { confirmRelease = false }) { Text("Отмена") } },
        )
    }
}

/** Venue → client, each with call and 2GIS buttons. */
@Composable
private fun Route(order: CourierOrder, compact: Boolean) {
    val v = order.venue
    Column {
        Stop(Icons.Filled.Storefront, C.primary, order.venueName, v?.address, v?.phone,
            mapUrl(v?.address, v?.latitude, v?.longitude), compact)
        Box(Modifier.padding(start = 13.dp).width(2.dp).height(14.dp).background(C.divider))
        Stop(Icons.Filled.Home, C.blue, order.deliveryAddress ?: "Адрес не указан", order.customerName,
            order.customerPhone, mapUrl(order.deliveryAddress, null, null), compact)
    }
}

@Composable
private fun Stop(icon: ImageVector, color: Color, title: String, subtitle: String?, phone: String?, map: String?, compact: Boolean) {
    val context = LocalContext.current
    fun open(uri: String) = runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(uri))) }
    fun dial(p: String) = runCatching { context.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + p.filter { it.isDigit() || it == '+' }))) }

    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(28.dp).clip(CircleShape).background(color), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Color.White, modifier = Modifier.size(15.dp))
        }
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = C.text, maxLines = 2, overflow = TextOverflow.Ellipsis)
            subtitle?.let { Text(it, fontSize = 14.sp, color = C.textSecondary) }
        }
        if (!compact) {
            phone?.let { RoundIcon(Icons.Filled.Phone) { dial(it) } }
            map?.let { Spacer(Modifier.width(8.dp)); RoundIcon(Icons.Filled.Map) { open(it) } }
        }
    }
}

@Composable
private fun RoundIcon(icon: ImageVector, onClick: () -> Unit) {
    Box(
        Modifier.size(40.dp).clip(CircleShape).background(C.primaryLight).clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) { Icon(icon, null, tint = C.primary, modifier = Modifier.size(20.dp)) }
}

/** 2GIS: the app opens these links if installed, otherwise the website. */
private fun mapUrl(address: String?, lat: Double?, lng: Double?): String? = when {
    lat != null && lng != null -> "https://2gis.kz/geo/$lng,$lat"
    !address.isNullOrBlank() -> "https://2gis.kz/search/" + Uri.encode(address)
    else -> null
}

@Composable
fun DeliveredDialog(order: CourierOrder, onDismiss: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        icon = { Icon(Icons.Filled.CheckCircle, null, tint = C.green, modifier = Modifier.size(56.dp)) },
        title = { Text("Заказ доставлен") },
        text = {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                Text("+${tenge(order.payout)}", fontSize = 32.sp, fontWeight = FontWeight.ExtraBold, color = C.green)
                Spacer(Modifier.height(6.dp))
                Text("Доставка ${tenge(order.deliveryFee)} − комиссия Lowlight ${tenge(order.commission)}",
                    fontSize = 14.sp, color = C.textSecondary, textAlign = TextAlign.Center)
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Отлично") } },
    )
}

// ---------- Earnings ----------

private val dateFormat = DateTimeFormatter.ofPattern("d MMM, HH:mm", Locale("ru")).withZone(ZoneId.systemDefault())

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EarningsScreen(vm: CourierViewModel) {
    var period by remember { mutableStateOf(Period.TODAY) }
    var earnings by remember { mutableStateOf<Earnings?>(null) }
    var loading by remember { mutableStateOf(false) }

    LaunchedEffect(period, vm.me?.todayDeliveries) {
        loading = true
        earnings = runCatching { vm.api.earnings(period) }.getOrNull()
        loading = false
    }

    LazyColumn(
        Modifier.fillMaxSize().background(C.background),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        item { Text("Заработок", fontSize = 32.sp, fontWeight = FontWeight.Bold, color = C.text) }
        item {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                Period.entries.forEachIndexed { i, p ->
                    SegmentedButton(
                        selected = period == p, onClick = { period = p },
                        shape = SegmentedButtonDefaults.itemShape(i, Period.entries.size),
                        colors = SegmentedButtonDefaults.colors(activeContainerColor = C.primaryLight, activeContentColor = C.primary),
                    ) { Text(p.title) }
                }
            }
        }
        item {
            val e = earnings
            Card {
                Column {
                    Text("К выплате", fontSize = 14.sp, color = C.textSecondary)
                    Text(tenge(e?.payout ?: 0.0), fontSize = 34.sp, fontWeight = FontWeight.ExtraBold, color = C.text)
                }
                InfoRow("Доставок", "${e?.deliveries ?: 0}")
                InfoRow("Оплата за доставки", tenge(e?.deliveryFees ?: 0.0))
                InfoRow("Комиссия Lowlight ${vm.me?.commissionPercent ?: 10}%", "− " + tenge(e?.commission ?: 0.0))
            }
        }
        item { Text("Доставки", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = C.textSecondary) }
        val orders = earnings?.orders.orEmpty()
        if (orders.isEmpty()) {
            item { Text(if (loading) "Загрузка…" else "За этот период доставок нет", color = C.textSecondary) }
        }
        items(orders, key = { it.id }) { o ->
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(C.card).padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) {
                    Text(o.venueName, fontSize = 16.sp, fontWeight = FontWeight.Medium, color = C.text)
                    Text(
                        listOfNotNull(o.deliveredAt?.let { dateFormat.format(it) }, o.deliveryAddress).joinToString(" · "),
                        fontSize = 13.sp, color = C.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
                Text("+${tenge(o.payout)}", fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = C.green)
            }
        }
    }
}

@Composable
private fun InfoRow(title: String, value: String) {
    Row(Modifier.fillMaxWidth()) {
        Text(title, fontSize = 16.sp, color = C.text, modifier = Modifier.weight(1f))
        Text(value, fontSize = 16.sp, color = C.textSecondary)
    }
}

// ---------- Profile ----------

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileScreen(vm: CourierViewModel) {
    var level by remember { mutableStateOf(vm.chime.level) }
    var confirmLogout by remember { mutableStateOf(false) }
    val me = vm.me

    Column(
        Modifier.fillMaxSize().background(C.background).verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text("Профиль", fontSize = 32.sp, fontWeight = FontWeight.Bold, color = C.text)
        Card {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.AccountCircle, null, tint = C.primary, modifier = Modifier.size(56.dp))
                Spacer(Modifier.width(14.dp))
                Column {
                    Text(me?.fullName ?: "Курьер", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = C.text)
                    Text(me?.phone ?: me?.email ?: "", fontSize = 15.sp, color = C.textSecondary)
                }
            }
        }

        Text("Сигнал нового заказа", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = C.textSecondary)
        Card {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                Chime.Level.entries.forEachIndexed { i, l ->
                    SegmentedButton(
                        selected = level == l,
                        onClick = { level = l; vm.chime.level = l; vm.chime.play() },
                        shape = SegmentedButtonDefaults.itemShape(i, Chime.Level.entries.size),
                        colors = SegmentedButtonDefaults.colors(activeContainerColor = C.primaryLight, activeContentColor = C.primary),
                        icon = {},
                    ) { Text(l.title, fontSize = 13.sp, maxLines = 1) }
                }
            }
            Text("Проверить звук", color = C.primary, fontSize = 16.sp,
                modifier = Modifier.clickable { vm.chime.play() }.padding(vertical = 4.dp))
        }

        Text("Как считается заработок", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = C.textSecondary)
        Card {
            Text(
                "Вы получаете оплату за доставку минус комиссию Lowlight ${me?.commissionPercent ?: 10}%. " +
                    "Например, за доставку 600 ₸ вы получите 540 ₸.",
                fontSize = 14.sp, color = C.textSecondary,
            )
        }

        Card {
            Text("Выйти из аккаунта", color = C.red, fontSize = 16.sp,
                modifier = Modifier.fillMaxWidth().clickable { confirmLogout = true })
        }
        Text("Подключено к серверу Lowlight.", fontSize = 13.sp, color = C.textSecondary)
    }

    if (confirmLogout) {
        AlertDialog(
            onDismissRequest = { confirmLogout = false },
            title = { Text("Выйти?") },
            text = { Text("Смена закончится, новые заказы перестанут приходить.") },
            confirmButton = { TextButton(onClick = { confirmLogout = false; vm.signOut() }) { Text("Выйти", color = C.red) } },
            dismissButton = { TextButton(onClick = { confirmLogout = false }) { Text("Отмена") } },
        )
    }
}
