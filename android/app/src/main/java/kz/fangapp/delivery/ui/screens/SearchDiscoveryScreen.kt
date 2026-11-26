package kz.fangapp.delivery.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Search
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
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.repository.MockData
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.components.SearchBarView
import kz.fangapp.delivery.ui.theme.*

enum class CuisineFilter(val key: String, val emoji: String) {
    ALL("cuisine_all", "⭐️"),
    PIZZA("cuisine_pizza", "🍕"),
    BURGERS("cuisine_burgers", "🍔"),
    KOREAN("cuisine_korean", "🥢"),
    ITALIAN("cuisine_italian", "🍝"),
    JAPANESE("cuisine_japanese", "🍣"),
    ASIAN("cuisine_asian", "🥡"),
    CHICKEN("cuisine_chicken", "🍗"),
    COFFEE("cuisine_coffee", "☕️"),
    DESSERT("cuisine_dessert", "🍰"),
    MEXICAN("cuisine_mexican", "🌮"),
    EASTERN("cuisine_eastern", "🥙"),
    SANDWICHES("cuisine_sandwiches", "🥪");

    fun matches(restaurant: Restaurant): Boolean {
        return when (this) {
            ALL -> true
            PIZZA -> restaurant.cuisineTypeEn.contains("Pizza", ignoreCase = true) ||
                    restaurant.name.contains("Pizza", ignoreCase = true) ||
                    restaurant.menuItems.any { it.categoryId == "cat_pizza" }
            BURGERS -> restaurant.cuisineTypeEn.contains("Burger", ignoreCase = true) ||
                    restaurant.name.contains("Burger", ignoreCase = true) ||
                    restaurant.menuItems.any { it.categoryId == "cat_burger" }
            KOREAN -> restaurant.cuisineTypeEn.contains("Korean", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Корей", ignoreCase = true) ||
                    restaurant.name.contains("Korean", ignoreCase = true) ||
                    restaurant.name.contains("Chon", ignoreCase = true) ||
                    restaurant.name.contains("Bapsang", ignoreCase = true)
            ITALIAN -> restaurant.cuisineTypeEn.contains("Italian", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Итальян", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Pizza", ignoreCase = true)
            JAPANESE -> restaurant.cuisineTypeEn.contains("Japanese", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Япон", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Sushi", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Udon", ignoreCase = true)
            ASIAN -> restaurant.cuisineTypeEn.contains("Asian", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Wok", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Chinese", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Азиат", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Китай", ignoreCase = true)
            CHICKEN -> restaurant.cuisineTypeEn.contains("Chicken", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Wings", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Куриц", ignoreCase = true)
            COFFEE -> restaurant.cuisineTypeEn.contains("Coffee", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Кофе", ignoreCase = true)
            DESSERT -> restaurant.cuisineTypeEn.contains("Dessert", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Bakery", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Десерт", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Выпеч", ignoreCase = true)
            MEXICAN -> restaurant.cuisineTypeEn.contains("Mexican", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Taco", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Мексикан", ignoreCase = true)
            EASTERN -> restaurant.cuisineTypeEn.contains("Turkish", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Kebab", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Восточ", ignoreCase = true)
            SANDWICHES -> restaurant.cuisineTypeEn.contains("Sandwich", ignoreCase = true) ||
                    restaurant.cuisineTypeEn.contains("Sub", ignoreCase = true) ||
                    restaurant.cuisineTypeRu.contains("Сэндвич", ignoreCase = true)
        }
    }
}

@Composable
fun SearchDiscoveryScreen(
    onSelectRestaurant: (Restaurant) -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var searchQuery by remember { mutableStateOf("") }
    var selectedCuisine by remember { mutableStateOf(CuisineFilter.ALL) }
    var selectedSortIndex by remember { mutableStateOf(0) }
    val allRestaurants = remember { MockData.restaurants }

    val sortOptions = listOf(
        Pair("filter_all", "⭐️"),
        Pair("filter_top_rated", "★"),
        Pair("filter_popular", "🔥"),
        Pair("filter_fast_delivery", "⚡️")
    )

    val filtered = remember(searchQuery, selectedCuisine, selectedSortIndex, allRestaurants) {
        var list = allRestaurants

        // 1. Filter by Cuisine (Food Type)
        if (selectedCuisine != CuisineFilter.ALL) {
            list = list.filter { selectedCuisine.matches(it) }
        }

        // 2. Filter by search query
        if (searchQuery.isNotEmpty()) {
            list = list.filter {
                it.name.contains(searchQuery, ignoreCase = true) ||
                it.cuisineType.contains(searchQuery, ignoreCase = true) ||
                it.menuItems.any { item -> item.name.contains(searchQuery, ignoreCase = true) }
            }
        }

        // 3. Sort
        when (selectedSortIndex) {
            1 -> list.sortedByDescending { it.rating }
            2 -> list.sortedByDescending { it.reviewsCount }
            3 -> list.sortedBy { it.deliveryTimeMin }
            else -> list
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(BackgroundLight),
        contentPadding = PaddingValues(bottom = 100.dp)
    ) {
        item {
            // Search Bar
            SearchBarView(
                query = searchQuery,
                onQueryChange = { searchQuery = it },
                placeholder = tr("search_placeholder"),
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
            )
        }

        item {
            // Cuisine Types Filter Chips Row (Pizza, Burgers, Korean, Italian, Japanese, etc.)
            LazyRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)
            ) {
                items(CuisineFilter.values()) { filter ->
                    val isSelected = selectedCuisine == filter
                    Box(
                        modifier = Modifier
                            .shadow(if (isSelected) 3.dp else 1.dp, CircleShape)
                            .clip(CircleShape)
                            .background(if (isSelected) PrimaryOrange else CardWhite)
                            .border(1.dp, if (isSelected) Color.Transparent else Color.Black.copy(alpha = 0.06f), CircleShape)
                            .clickable { selectedCuisine = filter }
                            .padding(horizontal = 14.dp, vertical = 8.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(text = filter.emoji, fontSize = 13.sp)
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(
                                text = tr(filter.key),
                                fontSize = 13.sp,
                                fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Medium,
                                color = if (isSelected) Color.White else TextDark
                            )
                        }
                    }
                }
            }
        }

        item {
            // Secondary Sort Options & Count Row
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 6.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                LazyRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.weight(1f)
                ) {
                    items(sortOptions.indices.toList()) { index ->
                        val (key, icon) = sortOptions[index]
                        val isSelected = selectedSortIndex == index
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(if (isSelected) PrimaryOrangeLight else CardWhite)
                                .border(
                                    1.dp,
                                    if (isSelected) PrimaryOrange.copy(alpha = 0.3f) else Color.Black.copy(alpha = 0.04f),
                                    CircleShape
                                )
                                .clickable { selectedSortIndex = index }
                                .padding(horizontal = 10.dp, vertical = 5.dp)
                        ) {
                            Text(
                                text = "$icon ${tr(key)}",
                                fontSize = 11.sp,
                                fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Normal,
                                color = if (isSelected) PrimaryOrange else TextGray
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.width(8.dp))

                Text(
                    text = String.format(tr("found_places_count"), filtered.size),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Medium,
                    color = TextGray
                )
            }
        }

        if (filtered.isEmpty()) {
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 60.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Icon(
                        imageVector = Icons.Default.Search,
                        contentDescription = null,
                        tint = TextMuted,
                        modifier = Modifier.size(54.dp)
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Text(
                        text = tr("no_places_found"),
                        fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = TextDark
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Button(
                        onClick = {
                            selectedCuisine = CuisineFilter.ALL
                            selectedSortIndex = 0
                            searchQuery = ""
                        },
                        colors = ButtonDefaults.buttonColors(containerColor = PrimaryOrangeLight),
                        shape = CircleShape
                    ) {
                        Text(
                            text = tr("reset_filters"),
                            color = PrimaryOrange,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium
                        )
                    }
                }
            }
        } else {
            items(filtered) { rest ->
                RestaurantCard(restaurant = rest, onSelect = { onSelectRestaurant(rest) })
            }
        }
    }
}
