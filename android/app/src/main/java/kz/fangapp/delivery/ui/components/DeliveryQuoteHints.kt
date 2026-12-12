package kz.fangapp.delivery.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.remote.DeliveryQuoteClient
import kz.fangapp.delivery.data.state.CartManager
import kz.fangapp.delivery.data.state.LocationManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.DiscountGreen
import kz.fangapp.delivery.ui.theme.PrimaryOrange
import kz.fangapp.delivery.ui.theme.TextGray

/** Re-prices delivery whenever the venue, address or basket changes. */
@Composable
fun DeliveryQuoteEffect() {
    LaunchedEffect(
        CartManager.activeRestaurantId.value,
        LocationManager.selectedAddress.value,
        LocationManager.hasCoordinates.value,
        CartManager.subtotal,
    ) { DeliveryQuoteClient.refresh() }
}

/** Under the delivery price: out-of-zone warning, high demand, and how much to add for cheaper delivery. */
@Composable
fun DeliveryQuoteHints() {
    val quote = DeliveryQuoteClient.quote.value
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        if (DeliveryQuoteClient.outOfZone.value) {
            Text(tr("out_of_zone_hint"), fontSize = 12.sp, color = PrimaryOrange)
            return@Column
        }
        if (quote == null) return@Column
        if (quote.surge && quote.fee > 0) {
            Text("⚡ " + tr("surge_hint"), fontSize = 12.sp, fontWeight = FontWeight.Medium, color = PrimaryOrange)
        }
        val add = quote.addForNextStep
        val next = quote.nextStepFee
        if (add != null && next != null && add > 0) {
            val fee = if (next <= 0) tr("delivery_free").lowercase() else formatTenge(next)
            Text(
                tr("next_step_hint").replace("{amount}", formatTenge(add)).replace("{fee}", fee),
                fontSize = 12.sp, color = DiscountGreen,
            )
        }
    }
}

/** Under the small-order fee row: from which basket it is not charged. */
@Composable
fun SmallOrderHint() {
    val threshold = DeliveryQuoteClient.quote.value?.smallOrderThreshold ?: return
    if (threshold > 0) {
        Text(tr("small_order_hint").replace("{amount}", formatTenge(threshold)), fontSize = 12.sp, color = TextGray)
    }
}
