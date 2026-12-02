package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.components.FoodVisualView
import kz.fangapp.delivery.ui.components.QuantityStepper
import kz.fangapp.delivery.ui.theme.*

@Composable
fun CartScreen(
    onProceedToCheckout: () -> Unit,
    onExploreFood: () -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var isEditing by remember { mutableStateOf(false) }

    if (CartManager.items.isEmpty()) {
        EmptyCart(onExploreFood = onExploreFood)
    } else {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .background(BackgroundLight),
            contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 100.dp)
        ) {
            item {
                // Header (Screenshot 4)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 8.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(text = tr("your_cart"), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = TextDark)
                    TextButton(onClick = { isEditing = !isEditing }) {
                        Text(
                            text = if (isEditing) tr("done") else tr("edit"),
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = PrimaryOrange
                        )
                    }
                }
            }

            // Items List
            items(CartManager.items) { item ->
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 6.dp),
                    shape = RoundedCornerShape(18.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        FoodVisualView(resName = item.menuItem.imageResName, size = 70.dp)
                        Spacer(modifier = Modifier.width(14.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(text = item.menuItem.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)
                            if (item.options.isNotEmpty()) {
                                Spacer(modifier = Modifier.height(2.dp))
                                Text(text = item.optionsSummary, fontSize = 12.sp, color = TextGray, maxLines = 2)
                            }
                            Spacer(modifier = Modifier.height(4.dp))
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(12.dp))
                                Spacer(modifier = Modifier.width(4.dp))
                                Text(text = String.format("%.1f", item.menuItem.rating), fontSize = 12.sp, color = TextGray)
                            }
                            Spacer(modifier = Modifier.height(4.dp))
                            Text(text = formatTenge(item.unitPrice), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                        }

                        if (isEditing) {
                            IconButton(onClick = { CartManager.removeItem(item.id) }) {
                                Icon(Icons.Default.Delete, contentDescription = null, tint = Color.Red)
                            }
                        } else {
                            QuantityStepper(
                                quantity = item.quantity,
                                onIncrement = { CartManager.increment(item) },
                                onDecrement = { CartManager.decrement(item) }
                            )
                        }
                    }
                }
            }

            item {
                Spacer(modifier = Modifier.height(14.dp))

                // Cost Summary Card (Screenshot 4)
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
                        SummaryRow(
                            label = tr("discount"),
                            value = "-${formatTenge(CartManager.discount)}",
                            valueColor = DiscountGreen
                        )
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

                Spacer(modifier = Modifier.height(16.dp))

                // Proceed to checkout button
                Button(
                    onClick = onProceedToCheckout,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(54.dp)
                        .shadow(4.dp, CircleShape),
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange)
                ) {
                    Text(text = tr("proceed_to_checkout"), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                }
            }
        }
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
            onClick = { CartManager.populateInitialMockCart() },
            colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrangeLight),
            shape = CircleShape
        ) {
            Text(text = tr("restore_demo_items"), color = PrimaryOrange, fontWeight = FontWeight.SemiBold)
        }
    }
}
