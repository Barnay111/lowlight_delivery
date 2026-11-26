package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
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
import kz.fangapp.delivery.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CheckoutScreen(
    onBack: () -> Unit,
    onOrderPlaced: () -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var selectedPayment by remember { mutableStateOf(PaymentMethod.CASH_ON_DELIVERY) }
    var showSuccessDialog by remember { mutableStateOf(false) }
    var placedOrder by remember { mutableStateOf<PlacedOrder?>(null) }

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
                                modifier = Modifier.clickable { }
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

                        PaymentOption(
                            title = tr("cash_on_delivery"),
                            isSelected = selectedPayment == PaymentMethod.CASH_ON_DELIVERY,
                            onSelect = { selectedPayment = PaymentMethod.CASH_ON_DELIVERY }
                        )

                        PaymentOption(
                            title = tr("pay_online"),
                            isSelected = selectedPayment == PaymentMethod.PAY_ONLINE,
                            onSelect = { selectedPayment = PaymentMethod.PAY_ONLINE }
                        )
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
                        SummaryRow(label = tr("delivery_fee"), value = formatTenge(CartManager.deliveryFee.value))
                        SummaryRow(label = tr("discount"), value = "-${formatTenge(CartManager.discount)}", valueColor = DiscountGreen)
                        Divider(color = DividerGray, thickness = 1.dp)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(text = tr("total"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = TextDark)
                            Text(text = formatTenge(CartManager.total), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark)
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
                            deliveryFee = CartManager.deliveryFee.value,
                            discount = CartManager.discount,
                            total = CartManager.total,
                            address = LocationManager.selectedAddress.value,
                            paymentMethod = selectedPayment.title,
                            orderType = "Delivery",
                            status = "Confirmed",
                            estimatedDeliveryTime = est
                        )
                        showSuccessDialog = true
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(54.dp)
                        .shadow(4.dp, CircleShape),
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange)
                ) {
                    Text(text = tr("place_order"), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
    }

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

@Composable
fun PaymentOption(
    title: String,
    isSelected: Boolean,
    onSelect: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onSelect() }
            .padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(text = title, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = TextDark)
        Spacer(modifier = Modifier.weight(1f))
        RadioButton(
            selected = isSelected,
            onClick = onSelect,
            colors = RadioButtonDefaults.colors(selectedColor = PrimaryOrange)
        )
    }
}
