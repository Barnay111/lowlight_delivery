package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.CardGiftcard
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CreditCard
import androidx.compose.material.icons.filled.Money
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.PaymentMethod
import kz.fangapp.delivery.data.model.PlacedOrder
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.components.StepProgressBar
import kz.fangapp.delivery.ui.components.DeliveryQuoteEffect
import kz.fangapp.delivery.ui.components.DeliveryQuoteHints
import kz.fangapp.delivery.ui.components.SmallOrderHint
import kz.fangapp.delivery.data.remote.DeliveryQuoteClient
import kz.fangapp.delivery.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CheckoutScreen(
    onBack: () -> Unit,
    onOrderPlaced: () -> Unit,
    onChangeAddress: () -> Unit = {}
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var showAddCard by remember { mutableStateOf(false) }
    val selectedCard = SavedCardsManager.selected
    // Android has no pickup flow yet, so a venue without couriers of its own cannot be ordered from here.
    val venueDelivers = CartManager.activeRestaurant?.deliveryEnabled ?: true
    val canSubmit = CartManager.items.isNotEmpty() && selectedCard != null && !DeliveryQuoteClient.outOfZone.value && venueDelivers
    var showSuccessDialog by remember { mutableStateOf(false) }
    var placedOrder by remember { mutableStateOf<PlacedOrder?>(null) }
    LaunchedEffect(Unit) { LoyaltyManager.refresh() }
    DeliveryQuoteEffect()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(tr("checkout"), fontWeight = FontWeight.Bold, fontSize = 18.sp) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.Default.ArrowBack, contentDescription = null, tint = TextDark)
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = BackgroundLight)
            )
        },
        containerColor = BackgroundLight
    ) { padding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            item {
                // Stepper: 1 Delivery, 2 Payment, 3 Review (Screenshot 5)
                StepProgressBar(
                    currentStep = 2,
                    step1Title = tr("step_delivery"),
                    step2Title = tr("step_payment"),
                    step3Title = tr("step_review")
                )
            }

            item {
                // Delivery Address Card
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(18.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp)
                    ) {
                        Text(text = tr("delivery_address"), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)
                        Spacer(modifier = Modifier.height(10.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.Top
                        ) {
                            Column {
                                Text(text = LocationManager.label.value, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                                Text(text = LocationManager.selectedAddress.value, fontSize = 13.sp, color = TextGray)
                            }
                            Text(
                                text = tr("change"),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = PrimaryOrange,
                                modifier = Modifier.clickable { onChangeAddress() }
                            )
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        Row {
                            Text(text = "${tr("time")}: ", fontSize = 13.sp, color = TextGray)
                            Text(text = if (lang == AppLanguage.EN) "35 - 40 min" else "35 - 40 мин", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = TextDark)
                        }
                    }
                }
            }

            item {
                // Payment Method Card (Screenshot 5)
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(18.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(14.dp)
                    ) {
                        Text(text = tr("payment_method"), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)

                        // Card payment only: saved cards + "Add card"
                        Column {
                            SavedCardsManager.cards.forEach { card ->
                                SavedCardRow(
                                    card = card,
                                    isSelected = selectedCard?.id == card.id,
                                    onSelect = { SavedCardsManager.select(card) },
                                    horizontalPadding = 0.dp
                                )
                            }
                            AddCardRow(horizontalPadding = 0.dp) { showAddCard = true }
                        }
                        if (selectedCard == null) {
                            Text(text = tr("add_card_to_order"), fontSize = 13.sp, color = PrimaryOrange)
                        }
                    }
                }
            }

            CartManager.activeRestaurant?.let { restaurant ->
                val balance = LoyaltyManager.balance(restaurant.id)
                if (restaurant.loyalty != null || balance > 0) item {
                    // Venue bonuses: spend / earn
                    val available = LoyaltyManager.maxRedeemable(restaurant, CartManager.subtotal)
                    Card(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(18.dp),
                        colors = CardDefaults.cardColors(containerColor = CardWhite),
                        elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                    ) {
                        Column(
                            modifier = Modifier.fillMaxWidth().padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Box(
                                    modifier = Modifier
                                        .size(38.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(PrimaryOrange.copy(alpha = 0.12f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.Default.CardGiftcard, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(20.dp))
                                }
                                Spacer(modifier = Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(tr("bonus_title"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                                    Text("${tr("bonus_balance")}: ${formatTenge(balance)}", fontSize = 12.sp, color = TextGray)
                                }
                                Switch(
                                    checked = CartManager.useBonuses.value && available > 0,
                                    onCheckedChange = { CartManager.useBonuses.value = it },
                                    enabled = available > 0,
                                    colors = SwitchDefaults.colors(checkedTrackColor = PrimaryOrange)
                                )
                            }
                            if (available > 0) {
                                Text(tr("bonus_can_spend").replace("{amount}", formatTenge(available)), fontSize = 12.sp, color = TextGray)
                            } else if (balance <= 0) {
                                Text(tr("bonus_none_yet"), fontSize = 12.sp, color = TextGray)
                            }
                            val earn = CartManager.bonusToEarn
                            if (earn > 0) {
                                Text(
                                    tr("bonus_will_earn").replace("{amount}", formatTenge(earn)),
                                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = DiscountGreen
                                )
                            }
                        }
                    }
                }
            }

            item {
                // Cost Breakdown Card
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(18.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        SummaryRow(label = tr("subtotal"), value = formatTenge(CartManager.subtotal))
                        SummaryRow(label = tr("delivery_fee"), value = deliveryFeeText(CartManager.deliveryFee.value))
                        DeliveryQuoteHints()
                        Text(
                            text = tr(if (venueDelivers) "venue_courier_note" else "pickup_only_hint"),
                            fontSize = 12.sp,
                            color = if (venueDelivers) TextGray else Color(0xFFB45309)
                        )
                        if (CartManager.smallOrderFee.value > 0) {
                            SummaryRow(label = tr("small_order_fee"), value = formatTenge(CartManager.smallOrderFee.value))
                            SmallOrderHint()
                        }
                        SummaryRow(label = tr("discount"), value = "-${formatTenge(CartManager.discount)}", valueColor = DiscountGreen)
                        if (CartManager.bonusToSpend > 0) {
                            SummaryRow(label = tr("bonus_paid_with"), value = "-${formatTenge(CartManager.bonusToSpend)}", valueColor = DiscountGreen)
                        }
                        Divider(color = DividerGray, thickness = 1.dp)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(text = tr("total"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = TextDark)
                            Text(text = formatTenge(CartManager.totalToPay), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark)
                        }
                    }
                }
            }

            item {
                Spacer(modifier = Modifier.height(10.dp))

                // Place Order Button (Screenshot 5)
                Button(
                    onClick = {
                        val est = if (lang == AppLanguage.EN) "35 - 40 min" else "35 - 40 мин"
                        placedOrder = PlacedOrder(
                            id = "#${(100000..999999).random()}",
                            restaurantName = CartManager.activeRestaurantName.value,
                            itemsCount = CartManager.totalItemCount,
                            subtotal = CartManager.subtotal,
                            deliveryFee = CartManager.deliveryFee.value + CartManager.smallOrderFee.value,
                            discount = CartManager.discount,
                            total = CartManager.totalToPay,
                            address = LocationManager.selectedAddress.value,
                            paymentMethod = "${PaymentMethod.PAY_ONLINE.title} · ${selectedCard?.maskedTitle.orEmpty()}",
                            orderType = "Delivery",
                            status = "Confirmed",
                            estimatedDeliveryTime = est,
                            bonusSpent = CartManager.bonusToSpend,
                            bonusToEarn = CartManager.bonusToEarn
                        ).also { order ->
                            // No order API on Android yet: the order stays local, so do its bonuses
                            CartManager.activeRestaurant?.let { restaurant ->
                                LoyaltyManager.recordOfflineOrder(order.id, restaurant, order.subtotal, order.bonusSpent)
                            }
                        }
                        showSuccessDialog = true
                    },
                    enabled = canSubmit,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(54.dp)
                        .shadow(if (canSubmit) 4.dp else 0.dp, CircleShape),
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange, disabledContainerColor = TextMuted)
                ) {
                    Text(text = tr("place_order"), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
    }

    if (showAddCard) AddCardDialog(onDismiss = { showAddCard = false })

    // Success Order Confirmation Dialog
    if (showSuccessDialog && placedOrder != null) {
        val order = placedOrder!!
        AlertDialog(
            onDismissRequest = {
                showSuccessDialog = false
                CartManager.clearCart()
                onOrderPlaced()
            },
            title = {
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                    Box(
                        modifier = Modifier
                            .size(60.dp)
                            .clip(CircleShape)
                            .background(PrimaryOrange),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Default.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(32.dp))
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                    Text(text = tr("order_success_title"), fontSize = 18.sp, fontWeight = FontWeight.Bold)
                }
            },
            text = {
                Column(modifier = Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(text = "${tr("order_id")}: ${order.id}", fontWeight = FontWeight.Medium)
                    Text(text = "${tr("estimated_arrival")}: 🔥 ${order.estimatedDeliveryTime}")
                    Text(text = "${tr("delivered_by")}: ${tr("venue_courier_short")}")
                    if (order.bonusSpent > 0) {
                        Text(text = "${tr("bonus_paid_with")}: -${formatTenge(order.bonusSpent)}", color = DiscountGreen)
                    }
                    if (order.bonusToEarn > 0) {
                        Text(text = "${tr("bonus_after_delivery")}: +${formatTenge(order.bonusToEarn)}", color = DiscountGreen)
                    }
                    Text(text = "${tr("amount_paid")}: ${formatTenge(order.total)}", fontWeight = FontWeight.Bold, color = PrimaryOrange)
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        showSuccessDialog = false
                        CartManager.clearCart()
                        onOrderPlaced()
                    },
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(text = tr("back_to_home"), color = Color.White)
                }
            }
        )
    }
}
