package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.ShoppingCart
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.components.FoodVisualView
import kz.fangapp.delivery.ui.components.DeliveryQuoteEffect
import kz.fangapp.delivery.ui.components.DeliveryQuoteHints
import kz.fangapp.delivery.ui.components.SmallOrderHint
import kz.fangapp.delivery.ui.theme.*

@Composable
fun CartScreen(
    onProceedToCheckout: () -> Unit,
    onExploreFood: () -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var isEditing by remember { mutableStateOf(false) }

    DeliveryQuoteEffect()

    if (CartManager.items.isEmpty()) {
        EmptyCart(onExploreFood = onExploreFood)
    } else {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .background(BackgroundLight),
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 100.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            item {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(text = tr("your_cart"), fontSize = 22.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                    TextButton(onClick = { isEditing = !isEditing }) {
                        Text(
                            text = if (isEditing) tr("done") else tr("edit"),
                            fontSize = 15.sp,
                            fontWeight = FontWeight.Medium,
                            color = PrimaryOrange
                        )
                    }
                }
            }

            // Items: plain rows, photo in a white shadowed tile
            items(CartManager.items) { item ->
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .shadow(6.dp, RoundedCornerShape(12.dp))
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color.White)
                            .padding(4.dp)
                    ) {
                        FoodVisualView(resName = item.menuItem.imageResName, size = 76.dp)
                    }
                    Spacer(modifier = Modifier.width(16.dp))
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text(text = item.menuItem.name, fontSize = 15.sp, fontWeight = FontWeight.Medium, color = TextDark, maxLines = 2)
                        if (item.options.isNotEmpty()) {
                            Text(text = item.optionsSummary, fontSize = 12.sp, color = TextGray, maxLines = 2)
                        }
                        if (item.menuItem.reviewsCount > 0) Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(13.dp))
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(text = String.format("%.1f", item.menuItem.rating), fontSize = 13.sp, color = TextGray)
                        }
                        Text(text = formatTenge(item.unitPrice), fontSize = 14.sp, color = TextGray)
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    if (isEditing) {
                        IconButton(onClick = { CartManager.removeItem(item.id) }) {
                            Icon(Icons.Default.Delete, contentDescription = null, tint = Color.Red)
                        }
                    } else {
                        PlainStepper(
                            quantity = item.quantity,
                            onIncrement = { CartManager.increment(item) },
                            onDecrement = { CartManager.decrement(item) }
                        )
                    }
                }
            }

            // Summary: plain rows, no card
            item {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(top = 6.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    CartSummaryRow(label = tr("subtotal"), value = formatTenge(CartManager.subtotal))
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        CartSummaryRow(label = tr("delivery_fee"), value = deliveryFeeText(CartManager.deliveryFee.value))
                        DeliveryQuoteHints()
                    }
                    if (CartManager.smallOrderFee.value > 0) {
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            CartSummaryRow(label = tr("small_order_fee"), value = formatTenge(CartManager.smallOrderFee.value))
                            SmallOrderHint()
                        }
                    }
                    if (CartManager.discount > 0) {
                        CartSummaryRow(
                            label = tr("discount"),
                            value = "-${formatTenge(CartManager.discount)}",
                            color = DiscountGreen
                        )
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(text = tr("total"), fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                        Text(text = formatTenge(CartManager.total), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark)
                    }
                }
            }

            item {
                Button(
                    onClick = onProceedToCheckout,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 4.dp)
                        .height(54.dp)
                        .shadow(6.dp, RoundedCornerShape(12.dp), ambientColor = PrimaryOrange, spotColor = PrimaryOrange),
                    shape = RoundedCornerShape(12.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange)
                ) {
                    Text(text = tr("proceed_to_checkout"), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
    }
}

/** "−  1  +" without a background, as in the mockup */
@Composable
private fun PlainStepper(quantity: Int, onIncrement: () -> Unit, onDecrement: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        IconButton(onClick = onDecrement, modifier = Modifier.size(32.dp)) {
            Icon(Icons.Default.Remove, contentDescription = null, tint = TextDark, modifier = Modifier.size(18.dp))
        }
        Text(text = "$quantity", fontSize = 15.sp, color = TextDark, modifier = Modifier.widthIn(min = 16.dp), textAlign = TextAlign.Center)
        IconButton(onClick = onIncrement, modifier = Modifier.size(32.dp)) {
            Icon(Icons.Default.Add, contentDescription = null, tint = TextDark, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
private fun CartSummaryRow(label: String, value: String, color: Color = TextDark) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(text = label, fontSize = 16.sp, fontWeight = FontWeight.Medium, color = color)
        Text(text = value, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = color)
    }
}

@Composable
fun SummaryRow(label: String, value: String, valueColor: Color = TextDark) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(text = label, fontSize = 14.sp, color = TextDark)
        Text(text = value, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = valueColor)
    }
}

@Composable
fun EmptyCart(onExploreFood: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(Icons.Default.ShoppingCart, contentDescription = null, tint = TextMuted, modifier = Modifier.size(64.dp))
        Spacer(modifier = Modifier.height(16.dp))
        Text(text = tr("cart_empty_title"), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark)
        Spacer(modifier = Modifier.height(8.dp))
        Text(text = tr("cart_empty_subtitle"), fontSize = 14.sp, color = TextGray)
        Spacer(modifier = Modifier.height(18.dp))
        Button(
            onClick = onExploreFood,
            colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrangeLight),
            shape = CircleShape
        ) {
            Text(text = tr("cart_browse_venues"), color = PrimaryOrange, fontWeight = FontWeight.SemiBold)
        }
    }
}
