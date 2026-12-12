package kz.fangapp.delivery.ui.screens

import kotlinx.coroutines.launch
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.background
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.CardGiftcard
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.FoodCategory
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.components.*
import kz.fangapp.delivery.ui.theme.*

@Composable
fun HomeScreen(
    onNavigateToSearch: () -> Unit,
    onSelectRestaurant: (Restaurant) -> Unit,
    onPickAddress: () -> Unit = {}
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var selectedCategoryId by remember { mutableStateOf<String?>(null) }
    // Catalog comes from the backend (PostgreSQL); see CatalogStore
    val restaurants = CatalogStore.restaurants
    val categories = CatalogStore.categories
    val catalogStatus = CatalogStore.status
    val scope = rememberCoroutineScope()

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(BackgroundLight),
        contentPadding = PaddingValues(bottom = 100.dp)
    ) {
        item {
            // Top Bar
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.weight(1f).clickable { onPickAddress() }
                ) {
                    Icon(Icons.Default.LocationOn, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(4.dp))
                    Text(
                        text = LocationManager.shortDisplay.value,
                        maxLines = 1,
                        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false),
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Medium,
                        color = TextDark
                    )
                    Icon(Icons.Default.KeyboardArrowDown, contentDescription = null, tint = TextGray, modifier = Modifier.size(16.dp))
                }

                Spacer(modifier = Modifier.width(8.dp))

                // Language Dropdown Pill
                LanguageDropdownPill()

                Spacer(modifier = Modifier.width(8.dp))

                // Notification Bell
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .shadow(2.dp, CircleShape)
                        .clip(CircleShape)
                        .background(CardWhite),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.Notifications, contentDescription = null, tint = TextDark, modifier = Modifier.size(18.dp))
                    Box(
                        modifier = Modifier
                            .size(7.dp)
                            .clip(CircleShape)
                            .background(PrimaryOrange)
                            .align(Alignment.TopEnd)
                            .offset(x = (-6).dp, y = 6.dp)
                    )
                }
            }
        }

        item {
            // Search Bar
            SearchBarView(
                query = "",
                onQueryChange = {},
                placeholder = tr("search_placeholder"),
                onSearchClick = onNavigateToSearch,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp)
            )
        }

        item {
            // 30% OFF Promo Banner (Screenshot 1)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 10.dp)
                    .height(148.dp)
                    .shadow(6.dp, RoundedCornerShape(18.dp))
                    .clip(RoundedCornerShape(18.dp))
                    .background(
                        Brush.linearGradient(listOf(Color(0xFFFF6600), Color(0xFFFF4500)))
                    )
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(horizontal = 20.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = tr("promo_discount"),
                            fontSize = 20.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White
                        )
                        Text(
                            text = tr("promo_subtitle"),
                            fontSize = 13.sp,
                            color = Color.White.copy(alpha = 0.95f)
                        )
                        Spacer(modifier = Modifier.height(12.dp))
                        Button(
                            onClick = {
                                restaurants.firstOrNull { it.id == "rest_bk" }?.let(onSelectRestaurant)
                            },
                            colors = ButtonDefaults.buttonColors(containerColor = Color.White),
                            shape = CircleShape,
                            contentPadding = PaddingValues(horizontal = 18.dp, vertical = 8.dp)
                        ) {
                            Text(
                                text = tr("order_now"),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = PrimaryOrange
                            )
                        }
                    }

                    // Burger Photo
                    FoodVisualView(
                        resName = "banner_burger",
                        size = 110.dp,
                        modifier = Modifier.clip(CircleShape)
                    )
                }
            }
        }

        item {
            // Categories Strip
            Column(modifier = Modifier.padding(top = 10.dp)) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(text = tr("categories"), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = TextDark)
                    Text(
                        text = tr("see_all"),
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium,
                        color = PrimaryOrange,
                        modifier = Modifier.clickable { onNavigateToSearch() }
                    )
                }

                Spacer(modifier = Modifier.height(12.dp))

                LazyRow(
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                    contentPadding = PaddingValues(horizontal = 16.dp)
                ) {
                    items(categories) { cat ->
                        val isSelected = selectedCategoryId == cat.id
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier.clickable {
                                selectedCategoryId = if (isSelected) null else cat.id
                            }
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(60.dp)
                                    .shadow(4.dp, CircleShape)
                                    .clip(CircleShape)
                                    .border(if (isSelected) 2.5.dp else 1.5.dp, if (isSelected) PrimaryOrange else Color.White, CircleShape)
                            ) {
                                FoodVisualView(resName = cat.imageResName, size = 60.dp)
                            }
                            Spacer(modifier = Modifier.height(6.dp))
                            Text(
                                text = cat.name,
                                fontSize = 12.sp,
                                fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Medium,
                                color = if (isSelected) PrimaryOrange else TextGray
                            )
                        }
                    }
                }
            }
        }

        item {
            // Popular Restaurants Header
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, end = 16.dp, top = 22.dp, bottom = 12.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(text = tr("popular_restaurants"), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = TextDark)
                Text(
                    text = tr("see_all"),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = PrimaryOrange,
                    modifier = Modifier.clickable { onNavigateToSearch() }
                )
            }
        }

        if (restaurants.isEmpty()) {
            item {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 40.dp, horizontal = 24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    if (catalogStatus == CatalogStore.Status.ERROR) {
                        Text(text = tr("catalog_error"), fontSize = 15.sp, color = TextGray, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                        Spacer(modifier = Modifier.height(14.dp))
                        Button(
                            onClick = { scope.launch { CatalogStore.refresh() } },
                            colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrange),
                            shape = RoundedCornerShape(14.dp)
                        ) { Text(tr("retry_btn")) }
                    } else {
                        CircularProgressIndicator(color = PrimaryOrange)
                    }
                }
            }
        }

        items(restaurants) { rest ->
            RestaurantCard(restaurant = rest, onSelect = { onSelectRestaurant(rest) })
        }
    }
}

@Composable
fun RestaurantCard(
    restaurant: Restaurant,
    onSelect: () -> Unit
) {
    val isFav = FavoritesManager.isFavorite(restaurant.id)

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 6.dp)
            .clickable { onSelect() },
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
            // Logo
            FoodVisualView(resName = restaurant.imageResName, size = 76.dp)

            Spacer(modifier = Modifier.width(14.dp))

            Column(modifier = Modifier.weight(1f)) {
                Text(text = restaurant.name, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = TextDark)
                Spacer(modifier = Modifier.height(4.dp))
                val loyalty = restaurant.loyalty?.takeIf { it.accrualPercent > 0 }
                if (restaurant.reviewsCount > 0 || loyalty != null) Row(verticalAlignment = Alignment.CenterVertically) {
                    if (restaurant.reviewsCount > 0) {
                        Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(13.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text(text = restaurant.formattedRating, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                        Spacer(modifier = Modifier.width(8.dp))
                    }
                    if (loyalty != null) {
                        // Venue's own bonus program: "+5%"
                        Row(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(PrimaryOrange.copy(alpha = 0.1f))
                                .padding(horizontal = 6.dp, vertical = 2.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Default.CardGiftcard, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(11.dp))
                            Spacer(modifier = Modifier.width(3.dp))
                            Text(text = "+${bonusPercent(loyalty.accrualPercent)}", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = PrimaryOrange)
                        }
                    }
                }
                Spacer(modifier = Modifier.height(4.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(text = "🔥", fontSize = 11.sp)
                    Spacer(modifier = Modifier.width(4.dp))
                    Text(text = restaurant.deliveryTimeDisplay, fontSize = 12.sp, color = TextGray)
                }
                Spacer(modifier = Modifier.height(2.dp))
                Text(text = restaurant.cuisineAndPriceDisplay, fontSize = 12.sp, color = TextGray)
            }

            IconButton(onClick = { FavoritesManager.toggleFavorite(restaurant.id) }) {
                Icon(
                    imageVector = if (isFav) Icons.Default.Favorite else Icons.Default.FavoriteBorder,
                    contentDescription = null,
                    tint = if (isFav) PrimaryOrange else TextMuted
                )
            }
        }
    }
}
