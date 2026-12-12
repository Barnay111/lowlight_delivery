package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.CardGiftcard
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.VenueLoyalty
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.CatalogStore
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.LoyaltyManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.*
import java.text.DateFormat
import java.util.Date

/** "5%" / "2.5%" */
fun bonusPercent(value: Double): String =
    if (value % 1.0 == 0.0) "${value.toInt()}%" else String.format(java.util.Locale.US, "%.1f%%", value)

/** "Начисляем 5% от суммы заказа. Бонусами можно оплатить до 30% заказа. Сгорают через 180 дней…" */
fun bonusRulesText(rules: VenueLoyalty): String =
    tr("bonus_rules")
        .replace("{accrual}", bonusPercent(rules.accrualPercent))
        .replace("{redeem}", bonusPercent(rules.maxRedeemPercent))
        .replace("{days}", rules.inactivityExpiryDays.toString())

/** "My bonuses": one balance per venue */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BonusesScreen(onBack: () -> Unit) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    LaunchedEffect(Unit) { LoyaltyManager.refresh() }
    val venues = LoyaltyManager.venues()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(tr("my_bonuses"), fontWeight = FontWeight.Bold, fontSize = 18.sp) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.Default.ArrowBack, contentDescription = null, tint = TextDark) }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = BackgroundLight)
            )
        },
        containerColor = BackgroundLight
    ) { padding ->
        LazyColumn(
            modifier = Modifier.fillMaxSize().padding(padding),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                BonusCard {
                    Text(tr("bonus_explainer"), fontSize = 13.sp, color = TextGray)
                }
            }
            if (venues.isEmpty()) {
                item {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(32.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Icon(Icons.Default.CardGiftcard, contentDescription = null, tint = TextMuted, modifier = Modifier.size(44.dp))
                        Text(tr("bonus_empty"), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                        Text(tr("bonus_empty_hint"), fontSize = 13.sp, color = TextGray, textAlign = TextAlign.Center)
                    }
                }
            } else {
                items(venues, key = { it.venueKey }) { v ->
                    val rules = CatalogStore.restaurant(v.venueKey)?.loyalty
                    BonusCard {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                v.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark,
                                maxLines = 1, modifier = Modifier.weight(1f)
                            )
                            Text(formatTenge(v.balance), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = PrimaryOrange)
                        }
                        if (v.pending > 0) {
                            Text(
                                tr("bonus_pending").replace("{amount}", formatTenge(v.pending)),
                                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = DiscountGreen
                            )
                        }
                        Text(
                            if (rules != null) bonusRulesText(rules) else tr("bonus_paused"),
                            fontSize = 12.sp, color = TextGray
                        )
                        val expires = v.expiresAt
                        if (expires != null && v.balance > 0) {
                            Text(
                                tr("bonus_expires").replace("{date}", DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(expires))),
                                fontSize = 12.sp, color = TextMuted
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BonusCard(content: @Composable ColumnScope.() -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp), content = content)
    }
}
