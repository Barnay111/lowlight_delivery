package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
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
import kotlinx.coroutines.launch
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.theme.*

@Composable
fun FavoritesScreen(
    onSelectRestaurant: (Restaurant) -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    val favorites = remember(FavoritesManager.favoriteRestaurantIds.size, CatalogStore.restaurants) {
        CatalogStore.restaurants.filter { FavoritesManager.isFavorite(it.id) }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(BackgroundLight),
        contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 100.dp)
    ) {
        item {
            Text(text = tr("tab_favorites"), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = TextDark)
            Spacer(modifier = Modifier.height(14.dp))
        }

        if (favorites.isEmpty()) {
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 100.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Icon(Icons.Default.FavoriteBorder, contentDescription = null, tint = TextMuted, modifier = Modifier.size(54.dp))
                    Spacer(modifier = Modifier.height(12.dp))
                    Text(text = tr("no_favorites"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = TextDark)
                    Text(text = tr("no_favorites_sub"), fontSize = 13.sp, color = TextGray)
                }
            }
        } else {
            items(favorites) { rest ->
                RestaurantCard(restaurant = rest, onSelect = { onSelectRestaurant(rest) })
            }
        }
    }
}

@Composable
fun ProfileScreen(
    onOpenPaymentMethods: () -> Unit = {},
    onOpenBonuses: () -> Unit = {},
    onPickAddress: () -> Unit = {}
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var languageDropdownExpanded by remember { mutableStateOf(false) }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(BackgroundLight),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        item {
            // Profile Header
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(containerColor = CardWhite),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(64.dp)
                            .clip(CircleShape)
                            .background(PrimaryOrangeLight),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Default.Person, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(36.dp))
                    }
                    Spacer(modifier = Modifier.width(16.dp))
                    Column {
                        val u = AuthManager.user
                        val phone = u?.phone?.let { p -> if (p.length == 12) "+7 ${p.substring(2, 5)} ${p.substring(5, 8)}-${p.substring(8, 10)}-${p.substring(10)}" else p }
                        // No name yet: the phone (or email) becomes the title and isn't repeated below
                        val lines = listOfNotNull(u?.name?.ifBlank { null }, phone, u?.email)
                        Text(text = lines.firstOrNull().orEmpty(), fontSize = 18.sp, fontWeight = FontWeight.Bold, color = TextDark)
                        lines.drop(1).forEach { Text(text = it, fontSize = 13.sp, color = TextGray) }
                    }
                }
            }
        }

        item {
            // Language Selection Dropdown Row (Screenshot 1-5 Localization)
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(containerColor = CardWhite),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Default.Language, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(20.dp))
                        Spacer(modifier = Modifier.width(12.dp))
                        Text(text = tr("app_language"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                    }

                    // Native Dropdown Menu Box
                    Box {
                        Row(
                            modifier = Modifier
                                .border(1.dp, Color.Black.copy(alpha = 0.08f), RoundedCornerShape(10.dp))
                                .clip(RoundedCornerShape(10.dp))
                                .background(BackgroundLight)
                                .clickable { languageDropdownExpanded = true }
                                .padding(horizontal = 12.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(text = "${lang.flag} ${lang.title}", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = TextDark)
                            Spacer(modifier = Modifier.width(6.dp))
                            Icon(Icons.Default.KeyboardArrowDown, contentDescription = null, tint = TextGray, modifier = Modifier.size(16.dp))
                        }

                        DropdownMenu(
                            expanded = languageDropdownExpanded,
                            onDismissRequest = { languageDropdownExpanded = false }
                        ) {
                            AppLanguage.values().forEach { l ->
                                DropdownMenuItem(
                                    text = {
                                        Row(verticalAlignment = Alignment.CenterVertically) {
                                            Text(text = "${l.flag} ${l.title}", fontSize = 14.sp)
                                            if (lang == l) {
                                                Spacer(modifier = Modifier.width(8.dp))
                                                Icon(Icons.Default.Check, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(16.dp))
                                            }
                                        }
                                    },
                                    onClick = {
                                        LocalizationManager.setLanguage(l)
                                        languageDropdownExpanded = false
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }

        item {
            // Options List
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(containerColor = CardWhite),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Column(modifier = Modifier.padding(vertical = 4.dp)) {
                    ProfileOptionItem(Icons.Default.LocationOn, tr("saved_addresses"), LocationManager.shortDisplay.value, onPickAddress)
                    Divider(color = DividerGray, thickness = 0.8.dp)
                    ProfileOptionItem(
                        Icons.Default.CreditCard,
                        tr("payment_methods"),
                        SavedCardsManager.selected?.let { "•••• ${it.last4}" } ?: "",
                        onOpenPaymentMethods
                    )
                    Divider(color = DividerGray, thickness = 0.8.dp)
                    ProfileOptionItem(
                        Icons.Default.CardGiftcard,
                        tr("my_bonuses"),
                        LoyaltyManager.totalBalance.let { if (it > 0) kz.fangapp.delivery.data.model.formatTenge(it) else "" },
                        onOpenBonuses
                    )
                    Divider(color = DividerGray, thickness = 0.8.dp)
                    ProfileOptionItem(Icons.Default.ShoppingBag, tr("order_history"), "")
                    Divider(color = DividerGray, thickness = 0.8.dp)
                    ProfileOptionItem(Icons.Default.Notifications, tr("notifications"), "")
                    Divider(color = DividerGray, thickness = 0.8.dp)
                    ProfileOptionItem(Icons.Default.Help, tr("help_support"), "")
                }
            }
        }

        item {
            // Legal documents
            val context = androidx.compose.ui.platform.LocalContext.current
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(containerColor = CardWhite),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Column(modifier = Modifier.padding(vertical = 4.dp)) {
                    LegalDocs.Doc.values().forEachIndexed { i, doc ->
                        if (i > 0) Divider(color = DividerGray, thickness = 0.8.dp)
                        ProfileOptionItem(
                            if (doc == LegalDocs.Doc.PRIVACY) Icons.Default.Lock else Icons.Default.Description,
                            tr(doc.titleKey), ""
                        ) { LegalDocs.open(context, doc) }
                    }
                }
            }
        }

        item {
            var confirmLogout by remember { mutableStateOf(false) }
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(containerColor = CardWhite),
                elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { confirmLogout = true }
                        .padding(horizontal = 16.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Default.Logout, contentDescription = null, tint = Color(0xFFE53935), modifier = Modifier.size(20.dp))
                    Spacer(modifier = Modifier.width(14.dp))
                    Text(text = tr("logout"), fontSize = 14.sp, fontWeight = FontWeight.Medium, color = Color(0xFFE53935))
                }
            }

            // Delete account (required by the stores; RK Law 94-V right to withdraw consent)
            var confirmDelete by remember { mutableStateOf(false) }
            var deleting by remember { mutableStateOf(false) }
            var deleteError by remember { mutableStateOf<String?>(null) }
            val scope = rememberCoroutineScope()
            Text(
                text = tr("delete_account"),
                fontSize = 13.sp,
                color = TextGray,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 18.dp)
                    .clickable(enabled = !deleting) { confirmDelete = true }
                    .padding(vertical = 8.dp),
                textAlign = androidx.compose.ui.text.style.TextAlign.Center
            )
            deleteError?.let {
                Text(tr(it), fontSize = 13.sp, color = Color(0xFFE53935), modifier = Modifier.fillMaxWidth(),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            }
            if (confirmDelete) {
                AlertDialog(
                    onDismissRequest = { confirmDelete = false },
                    title = { Text(tr("delete_account_confirm")) },
                    text = { Text(tr("delete_account_text")) },
                    confirmButton = {
                        TextButton(onClick = {
                            confirmDelete = false
                            deleting = true
                            scope.launch {
                                deleteError = AuthManager.deleteAccount()
                                deleting = false
                            }
                        }) { Text(tr("delete_account_action"), color = Color(0xFFE53935)) }
                    },
                    dismissButton = {
                        TextButton(onClick = { confirmDelete = false }) { Text(tr("cancel"), color = TextDark) }
                    }
                )
            }
            if (confirmLogout) {
                AlertDialog(
                    onDismissRequest = { confirmLogout = false },
                    title = { Text(tr("logout_confirm")) },
                    confirmButton = {
                        TextButton(onClick = { confirmLogout = false; AuthManager.logout() }) {
                            Text(tr("logout"), color = Color(0xFFE53935))
                        }
                    },
                    dismissButton = {
                        TextButton(onClick = { confirmLogout = false }) { Text(tr("cancel"), color = TextDark) }
                    }
                )
            }
        }
    }
}

@Composable
fun ProfileOptionItem(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    detail: String,
    onClick: () -> Unit = {}
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onClick() }
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(20.dp))
        Spacer(modifier = Modifier.width(14.dp))
        Text(text = title, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = TextDark)
        Spacer(modifier = Modifier.weight(1f))
        if (detail.isNotEmpty()) {
            Text(
                text = detail,
                fontSize = 13.sp,
                color = TextGray,
                maxLines = 1,
                overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                modifier = Modifier.widthIn(max = 160.dp)
            )
            Spacer(modifier = Modifier.width(6.dp))
        }
        Icon(Icons.Default.ChevronRight, contentDescription = null, tint = TextMuted, modifier = Modifier.size(18.dp))
    }
}
