package kz.fangapp.delivery.ui.screens

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import kz.fangapp.delivery.data.repository.MockData
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.ArrowForward
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Info
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.FoodMenuItem
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.components.FoodVisualView
import kz.fangapp.delivery.ui.theme.*

@Composable
fun RestaurantDetailScreen(
    restaurant: Restaurant,
    onBack: () -> Unit,
    onViewCart: () -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var selectedTab by remember { mutableStateOf(0) }
    var selectedCategoryId by remember { mutableStateOf<String?>(null) }
    val isFav = FavoritesManager.isFavorite(restaurant.id)

    val itemCategoryIds = remember(restaurant) { restaurant.menuItems.map { it.categoryId }.toSet() }
    val availableCategories = remember(itemCategoryIds, lang) {
        listOf(Triple("all", tr("all_category"), "⭐️")) +
            MockData.categories.filter { itemCategoryIds.contains(it.id) }.map {
                Triple(it.id, it.name, it.iconEmoji)
            }
    }
    val filteredMenuItems = remember(selectedCategoryId, restaurant) {
        if (selectedCategoryId != null && selectedCategoryId != "all") {
            restaurant.menuItems.filter { it.categoryId == selectedCategoryId }
        } else {
            restaurant.menuItems
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .background(BackgroundLight),
            contentPadding = PaddingValues(bottom = 120.dp)
        ) {
            item {
                // Hero Cover Banner with Logo (Screenshot 3)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(280.dp)
                        .background(
                            Brush.verticalGradient(listOf(Color(0xFF1A1715), Color(0xFF0D0C0B)))
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    FoodVisualView(
                        resName = restaurant.imageResName,
                        size = 120.dp
                    )
                }
            }

            item {
                // Overlapping Info Sheet
                Card(
                    modifier = Modifier
                        .fillMaxWidth()
                        .offset(y = (-24).dp),
                    shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 0.dp)
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(20.dp)
                    ) {
                        Text(text = restaurant.name, fontSize = 22.sp, fontWeight = FontWeight.Bold, color = TextDark)
                        Spacer(modifier = Modifier.height(8.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(14.dp))
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(text = "${restaurant.formattedRating} (${restaurant.formattedReviewsCount})", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = TextDark)
                            Text(text = " • ", color = TextMuted)
                            Text(text = "🔥 ${restaurant.deliveryTimeDisplay}", fontSize = 13.sp, color = TextGray)
                        }
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(text = restaurant.cuisineAndPriceDisplay, fontSize = 13.sp, color = TextGray)
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(text = tr("free_delivery_above"), fontSize = 12.sp, color = TextGray)

                        Spacer(modifier = Modifier.height(18.dp))

                        // Segment Tabs: Menu, Reviews, Info
                        val tabs = listOf("menu", "reviews", "info")
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(32.dp)
                        ) {
                            tabs.forEachIndexed { index, tabKey ->
                                val isSelected = selectedTab == index
                                Column(
                                    modifier = Modifier.clickable { selectedTab = index }
                                ) {
                                    Text(
                                        text = tr(tabKey),
                                        fontSize = 15.sp,
                                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                        color = if (isSelected) PrimaryOrange else TextGray
                                    )
                                    Spacer(modifier = Modifier.height(6.dp))
                                    Box(
                                        modifier = Modifier
                                            .height(2.5.dp)
                                            .width(40.dp)
                                            .background(if (isSelected) PrimaryOrange else Color.Transparent)
                                    )
                                }
                            }
                        }
                        Divider(color = DividerGray, thickness = 1.dp)
                    }
                }
            }

            // Menu Items List with Category Filter Chips
            if (selectedTab == 0) {
                item {
                    LazyRow(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 10.dp),
                        contentPadding = PaddingValues(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(availableCategories) { cat ->
                            val isSelected = (selectedCategoryId == cat.first) || (selectedCategoryId == null && cat.first == "all")
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (isSelected) PrimaryOrange else Color(0xFFF2F3F5))
                                    .clickable {
                                        selectedCategoryId = if (cat.first == "all") null else cat.first
                                    }
                                    .padding(horizontal = 14.dp, vertical = 8.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Text(text = cat.third, fontSize = 13.sp)
                                    Text(
                                        text = cat.second,
                                        fontSize = 13.sp,
                                        fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                        color = if (isSelected) Color.White else TextDark
                                    )
                                }
                            }
                        }
                    }
                }

                if (filteredMenuItems.isEmpty()) {
                    item {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 32.dp),
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(
                                text = tr("no_dishes_in_category"),
                                fontSize = 14.sp,
                                color = TextGray
                            )
                        }
                    }
                } else {
                    items(filteredMenuItems) { dish ->
                        MenuItemRow(dish = dish, onAddToCart = { CartManager.addItem(dish, restaurant) })
                    }
                }
            } else if (selectedTab == 2) {
                item {
                    InfoTabContent(restaurant = restaurant, lang = lang)
                }
            }
        }

        // Top Floating Back & Heart buttons
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(horizontal = 20.dp, vertical = 10.dp),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            FloatingCircleButton(icon = Icons.Default.ArrowBack, onClick = onBack)
            FloatingCircleButton(
                icon = if (isFav) Icons.Default.Favorite else Icons.Default.FavoriteBorder,
                tint = if (isFav) PrimaryOrange else TextDark,
                onClick = { FavoritesManager.toggleFavorite(restaurant.id) }
            )
        }

        // Bottom Floating "View Cart" Bar
        if (CartManager.items.isNotEmpty()) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(16.dp)
                    .fillMaxWidth()
                    .shadow(8.dp, CircleShape)
                    .clip(CircleShape)
                    .background(PrimaryOrange)
                    .clickable { onViewCart() }
                    .padding(horizontal = 22.dp, vertical = 14.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column {
                        Text(
                            text = "${CartManager.totalItemCount} ${tr("items_in_cart")}",
                            fontSize = 12.sp,
                            color = Color.White.copy(alpha = 0.85f)
                        )
                        Text(
                            text = formatTenge(CartManager.total),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White
                        )
                    }
                    Spacer(modifier = Modifier.weight(1f))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(text = tr("view_cart"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                        Spacer(modifier = Modifier.width(6.dp))
                        Icon(Icons.Default.ArrowForward, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                    }
                }
            }
        }
    }
}

@Composable
fun MenuItemRow(
    dish: FoodMenuItem,
    onAddToCart: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        FoodVisualView(resName = dish.imageResName, size = 76.dp)
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(text = dish.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)
            Spacer(modifier = Modifier.height(4.dp))
            Text(text = dish.formattedPrice, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = PrimaryOrange)
            Spacer(modifier = Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(12.dp))
                Spacer(modifier = Modifier.width(4.dp))
                Text(text = String.format("%.1f", dish.rating), fontSize = 12.sp, color = TextGray)
            }
        }

        // Orange "+" button
        Box(
            modifier = Modifier
                .size(36.dp)
                .shadow(4.dp, CircleShape)
                .clip(CircleShape)
                .background(PrimaryOrange)
                .clickable { onAddToCart() },
            contentAlignment = Alignment.Center
        ) {
            Text(text = "+", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Color.White)
        }
    }
}

@Composable
fun FloatingCircleButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: Color = TextDark,
    onClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .size(40.dp)
            .shadow(4.dp, CircleShape)
            .clip(CircleShape)
            .background(Color.White)
            .clickable { onClick() },
        contentAlignment = Alignment.Center
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = tint, modifier = Modifier.size(18.dp))
    }
}

@Composable
fun InfoTabContent(restaurant: Restaurant, lang: AppLanguage) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // 1. Address Card
        InfoCard(
            icon = Icons.Default.Place,
            iconColor = PrimaryOrange,
            title = tr("restaurant_address_title"),
            mainText = restaurant.address,
            subText = tr("restaurant_address_subtitle"),
            badge = "3.2 км"
        )

        // 2. Working Hours Card
        InfoCard(
            icon = Icons.Default.Info,
            iconColor = Color(0xFF00BA88),
            title = tr("working_hours_title"),
            mainText = if (lang == AppLanguage.KK) "Күн сайын: 10:00 – 23:30" else "Ежедневно: 10:00 – 23:30",
            subText = tr("working_hours_subtitle"),
            badge = tr("now_open_badge")
        )

        // 3. Contacts & Phone Card
        InfoCard(
            icon = Icons.Default.Phone,
            iconColor = Color(0xFF2F80ED),
            title = tr("contacts_title"),
            mainText = "+7 (727) 355-12-12",
            subText = tr("contacts_subtitle"),
            badge = tr("support_badge")
        )
    }
}

@Composable
fun InfoCard(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    iconColor: Color,
    title: String,
    mainText: String,
    subText: String,
    badge: String? = null
) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFFF9FAFB)),
        elevation = CardDefaults.cardElevation(defaultElevation = 0.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .size(46.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(iconColor.copy(alpha = 0.12f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(imageVector = icon, contentDescription = null, tint = iconColor, modifier = Modifier.size(20.dp))
                }

                Spacer(modifier = Modifier.width(14.dp))

                Column(modifier = Modifier.weight(1f)) {
                    Text(text = title, fontSize = 12.sp, color = TextGray)
                    Spacer(modifier = Modifier.height(2.dp))
                    Text(text = mainText, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)
                }

                if (badge != null) {
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(iconColor.copy(alpha = 0.12f))
                            .padding(horizontal = 9.dp, vertical = 4.dp)
                    ) {
                        Text(text = badge, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = iconColor)
                    }
                }
            }

            HorizontalDivider(color = Color.Black.copy(alpha = 0.05f))

            Text(text = subText, fontSize = 13.sp, color = TextGray)
        }
    }
}
