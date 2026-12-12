package kz.fangapp.delivery.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material.icons.outlined.DeliveryDining
import androidx.compose.material.icons.outlined.DirectionsWalk
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kz.fangapp.delivery.data.model.FoodMenuItem
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.model.formatTenge
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.theme.*

private data class MenuSection(val id: String, val title: String, val items: List<FoodMenuItem>)

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun RestaurantDetailScreen(
    restaurant: Restaurant,
    onBack: () -> Unit,
    onViewCart: () -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()

    var selectedTab by remember { mutableIntStateOf(0) }
    var isSearchingMenu by remember { mutableStateOf(false) }
    var menuQuery by remember { mutableStateOf("") }
    var openedItem by remember { mutableStateOf<FoodMenuItem?>(null) }
    var toast by remember { mutableStateOf<String?>(null) }
    val searchFocus = remember { FocusRequester() }
    val isFav = FavoritesManager.isFavorite(restaurant.id)
    val orderType by CartManager.orderType

    val sections = remember(restaurant, menuQuery, lang) {
        val q = menuQuery.trim()
        // Sections come from the backend (the venue's own menu categories), in the venue's order
        restaurant.menuItems
            .filter { q.isEmpty() || it.name.contains(q, true) || it.description.contains(q, true) }
            .groupBy { it.sectionRu ?: "—" }
            .map { (key, items) -> MenuSection("sec_$key", items.first().section ?: tr("all_category"), items) }
    }
    val coverRes = remember(restaurant) {
        restaurant.bannerResName.takeIf { it.isNotEmpty() && !kz.fangapp.delivery.ui.components.isLogoImage(it) }
            ?: restaurant.menuItems.firstOrNull { it.isPopular && it.imageResName.isNotEmpty() }?.imageResName
            ?: restaurant.menuItems.firstOrNull { it.imageResName.isNotEmpty() }?.imageResName
            ?: ""
    }

    // LazyColumn indexes: 0 hero, 1 header, 2 tabs, then menu content
    val fixedItems = 3
    val menuHeaderItems = if (isSearchingMenu) 1 else 0
    val chipsIndex = fixedItems + menuHeaderItems
    val sectionIndexes = remember(sections, chipsIndex) {
        var idx = chipsIndex + 1
        sections.associate { sec ->
            val start = idx
            idx += 1 + sec.items.size
            sec.id to start
        }
    }
    val activeSection by remember(sectionIndexes) {
        derivedStateOf {
            val first = listState.firstVisibleItemIndex + 1
            sectionIndexes.entries.lastOrNull { it.value <= first }?.key ?: sections.firstOrNull()?.id
        }
    }

    fun addQuick(item: FoodMenuItem) {
        CartManager.addItem(item, restaurant)
        toast = "${item.name} · ${tr("added_to_cart_toast")}"
    }

    LaunchedEffect(toast) {
        if (toast != null) {
            delay(1800)
            toast = null
        }
    }

    Box(modifier = Modifier.fillMaxSize().background(CardWhite)) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 120.dp)
        ) {
            // Hero: full-bleed cover; a white rounded sheet edge overlaps its bottom
            item {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(300.dp)
                        .background(Brush.verticalGradient(listOf(Color(0xFFFF8A50), PrimaryOrange)))
                ) {
                    if (coverRes.isNotEmpty()) {
                        kz.fangapp.delivery.ui.components.CatalogImage(
                            src = coverRes,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize()
                        )
                    }
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Brush.verticalGradient(0f to Color.Black.copy(alpha = 0.35f), 0.5f to Color.Transparent))
                    )
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(28.dp)
                            .clip(RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp))
                            .background(CardWhite)
                    )
                }
            }

            // Centered header: name · ★ rating (reviews)  🛵 time · cuisine · delivery fee
            item {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 0.dp, bottom = 16.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = restaurant.name,
                        fontSize = 21.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = TextDark,
                        maxLines = 2,
                        textAlign = TextAlign.Center
                    )
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (restaurant.reviewsCount > 0) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(16.dp))
                            Spacer(modifier = Modifier.width(5.dp))
                            Text(
                                text = "${restaurant.formattedRating}  (${restaurant.formattedReviewsCount})",
                                fontSize = 14.sp,
                                color = TextGray
                            )
                            Spacer(modifier = Modifier.width(18.dp))
                        }
                        Icon(Icons.Default.DeliveryDining, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(5.dp))
                        Text(text = restaurant.deliveryTimeDisplay, fontSize = 14.sp, color = TextGray)
                    }
                    Text(
                        text = restaurant.cuisineAndPriceDisplay,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Medium,
                        color = TextDark,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    val bonusBalance = LoyaltyManager.balance(restaurant.id)
                    if (restaurant.loyalty != null || bonusBalance > 0) {
                        // "Бонусы 5% · у вас 1 250 ₸"; opens the Info tab with the rules
                        Row(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(PrimaryOrange.copy(alpha = 0.1f))
                                .clickable { selectedTab = 2 }
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Default.CardGiftcard, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(15.dp))
                            Spacer(modifier = Modifier.width(6.dp))
                            val label = restaurant.loyalty?.let { tr("bonus_badge").replace("{percent}", bonusPercent(it.accrualPercent)) }
                                ?: tr("bonus_title")
                            val yours = if (bonusBalance > 0) " · ${tr("bonus_yours")} ${formatTenge(bonusBalance)}" else ""
                            Text(text = label + yours, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = PrimaryOrange)
                        }
                    }
                    if (!restaurant.isOpen) {
                        Text(text = tr("closed_badge"), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFFB45309))
                    } else if (!restaurant.deliveryEnabled) {
                        Text(text = tr("pickup_only_hint"), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Color(0xFFB45309))
                    } else {
                        Text(
                            text = "${tr("delivery_fee")}: ${deliveryFeeText(restaurant.deliveryFee)}",
                            fontSize = 14.sp,
                            color = TextGray
                        )
                        Text(text = "🚲 ${tr("venue_courier_note")}", fontSize = 13.sp, color = TextGray)
                    }
                }
            }

            // Tabs: Menu · Reviews · Info, evenly spread
            item {
                Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp)) {
                    listOf("menu", "reviews", "info").forEachIndexed { index, key ->
                        val isSelected = selectedTab == index
                        Column(
                            modifier = Modifier.weight(1f).clickable { selectedTab = index },
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Text(
                                text = tr(key),
                                fontSize = 15.sp,
                                fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Medium,
                                color = if (isSelected) PrimaryOrange else TextDark
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Box(
                                modifier = Modifier
                                    .width(64.dp)
                                    .height(2.5.dp)
                                    .clip(CircleShape)
                                    .background(if (isSelected) PrimaryOrange else Color.Transparent)
                            )
                        }
                    }
                }
            }

            when (selectedTab) {
                0 -> {
                    if (isSearchingMenu) {
                        item {
                            LaunchedEffect(Unit) { searchFocus.requestFocus() }
                            Row(
                                modifier = Modifier
                                    .padding(start = 20.dp, end = 20.dp, top = 14.dp)
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(Color(0xFFF2F3F5))
                                    .padding(horizontal = 14.dp, vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Default.Search, contentDescription = null, tint = TextGray, modifier = Modifier.size(20.dp))
                                Spacer(modifier = Modifier.width(10.dp))
                                BasicTextField(
                                    value = menuQuery,
                                    onValueChange = { menuQuery = it },
                                    singleLine = true,
                                    textStyle = TextStyle(fontSize = 15.sp, color = TextDark),
                                    modifier = Modifier.weight(1f).focusRequester(searchFocus),
                                    decorationBox = { inner ->
                                        if (menuQuery.isEmpty()) Text(tr("search_menu_placeholder"), fontSize = 15.sp, color = TextGray)
                                        inner()
                                    }
                                )
                                Icon(
                                    Icons.Default.Close,
                                    contentDescription = null,
                                    tint = TextGray,
                                    modifier = Modifier.size(20.dp).clickable {
                                        menuQuery = ""
                                        isSearchingMenu = false
                                    }
                                )
                            }
                        }
                    }

                    // Sticky category chips
                    stickyHeader {
                        // When pinned, leave room for the floating buttons above the chips
                        val pinned = listState.firstVisibleItemIndex >= chipsIndex
                        LazyRow(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(CardWhite)
                                .then(if (pinned) Modifier.statusBarsPadding().padding(top = 60.dp) else Modifier)
                                .padding(vertical = 10.dp),
                            contentPadding = PaddingValues(horizontal = 20.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            items(sections, key = { it.id }) { sec ->
                                val isSelected = activeSection == sec.id
                                Text(
                                    text = sec.title,
                                    fontSize = 14.sp,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                    color = if (isSelected) Color.White else TextDark,
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(if (isSelected) TextDark else Color(0xFFF2F3F5))
                                        .clickable {
                                            sectionIndexes[sec.id]?.let { idx ->
                                                scope.launch { listState.animateScrollToItem(idx) }
                                            }
                                        }
                                        .padding(horizontal = 16.dp, vertical = 9.dp)
                                )
                            }
                        }
                    }

                    if (sections.isEmpty()) {
                        item {
                            Text(
                                text = if (menuQuery.isBlank()) tr("no_dishes_in_category") else tr("nothing_found_menu"),
                                fontSize = 14.sp,
                                color = TextGray,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth().padding(vertical = 32.dp)
                            )
                        }
                    }

                    sections.forEach { sec ->
                        item(key = "sec_${sec.id}") {
                            Text(
                                text = sec.title,
                                fontSize = 19.sp,
                                fontWeight = FontWeight.Bold,
                                color = TextDark,
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 12.dp)
                            )
                        }
                        sec.items.forEach { dish ->
                            item(key = "dish_${sec.id}_${dish.id}") {
                                DishRow(
                                    item = dish,
                                    inCart = CartManager.countFor(dish.id),
                                    onOpen = { openedItem = dish },
                                    onAdd = { addQuick(dish) }
                                )
                            }
                        }
                    }
                }
                1 -> item {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(vertical = 32.dp, horizontal = 20.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        if (restaurant.reviewsCount == 0) {
                            Text(text = tr("no_reviews_yet"), fontSize = 14.sp, color = TextGray)
                        } else {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(28.dp))
                                Spacer(modifier = Modifier.width(6.dp))
                                Text(text = restaurant.formattedRating, fontSize = 28.sp, fontWeight = FontWeight.ExtraBold, color = TextDark)
                            }
                            Spacer(modifier = Modifier.height(6.dp))
                            Text(
                                text = String.format(tr("reviews_summary"), restaurant.reviewsCount, restaurant.formattedRating),
                                fontSize = 14.sp,
                                color = TextGray
                            )
                        }
                    }
                }
                else -> item { InfoTabContent(restaurant = restaurant, lang = lang) }
            }
        }

        // Floating buttons: back · search · favorite · share (white bar with the name once scrolled)
        val scrolled by remember { derivedStateOf { listState.firstVisibleItemIndex > 0 } }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .then(if (scrolled) Modifier.shadow(2.dp).background(CardWhite) else Modifier)
                .statusBarsPadding()
                .padding(horizontal = 20.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            FloatingCircleButton(icon = Icons.Default.ArrowBack, onClick = onBack)
            Box(modifier = Modifier.weight(1f)) {
                if (scrolled) {
                    Text(
                        text = restaurant.name,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        color = TextDark,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
            FloatingCircleButton(icon = Icons.Default.Search) {
                selectedTab = 0
                isSearchingMenu = true
                scope.launch { listState.animateScrollToItem(fixedItems) }
            }
            FloatingCircleButton(
                icon = if (isFav) Icons.Default.Favorite else Icons.Default.FavoriteBorder,
                tint = if (isFav) PrimaryOrange else TextDark,
                onClick = { FavoritesManager.toggleFavorite(restaurant.id) }
            )
            FloatingCircleButton(icon = Icons.Default.Share) {
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, "${restaurant.name} — ${restaurant.address}")
                }
                context.startActivity(Intent.createChooser(send, tr("share")))
            }
        }

        // "Added to cart" toast
        AnimatedVisibility(
            visible = toast != null,
            enter = fadeIn() + slideInVertically { -it },
            exit = fadeOut() + slideOutVertically { -it },
            modifier = Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(top = 64.dp)
        ) {
            Row(
                modifier = Modifier
                    .padding(horizontal = 24.dp)
                    .shadow(6.dp, CircleShape)
                    .clip(CircleShape)
                    .background(TextDark)
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Default.CheckCircle, contentDescription = null, tint = DiscountGreen, modifier = Modifier.size(18.dp))
                Spacer(modifier = Modifier.width(8.dp))
                Text(text = toast.orEmpty(), fontSize = 14.sp, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }

        // Bottom floating "View cart" bar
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
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column {
                        Text(
                            text = "${CartManager.totalItemCount} ${tr("items_in_cart")}",
                            fontSize = 12.sp,
                            color = Color.White.copy(alpha = 0.85f)
                        )
                        Text(text = formatTenge(CartManager.total), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                    Spacer(modifier = Modifier.weight(1f))
                    Text(text = tr("view_cart"), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                    Spacer(modifier = Modifier.width(6.dp))
                    Icon(Icons.Default.ArrowForward, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                }
            }
        }
    }

    openedItem?.let { item ->
        DishDetailSheet(
            item = item,
            restaurant = restaurant,
            onDismiss = { openedItem = null },
            onAdded = { added, qty -> toast = "${added.name} ×$qty · ${tr("added_to_cart_toast")}" }
        )
    }
}

/** Menu row: photo · name / price / rating · round orange "+" */
@Composable
private fun DishRow(item: FoodMenuItem, inCart: Int, onOpen: () -> Unit, onAdd: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onOpen)
            .padding(horizontal = 20.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(104.dp)
                .clip(RoundedCornerShape(14.dp))
                .background(Color(0xFFF2F3F5)),
            contentAlignment = Alignment.Center
        ) {
            if (item.imageResName.isNotEmpty()) {
                kz.fangapp.delivery.ui.components.CatalogImage(
                    src = item.imageResName,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            } else {
                Icon(Icons.Default.Restaurant, contentDescription = null, tint = TextMuted, modifier = Modifier.size(26.dp))
            }
        }
        Spacer(modifier = Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(text = item.name, fontSize = 15.sp, fontWeight = FontWeight.Medium, color = TextDark, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(text = item.formattedPrice, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = TextDark)
                item.formattedOriginalPrice?.let { old ->
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(text = old, fontSize = 12.sp, color = TextMuted, textDecoration = TextDecoration.LineThrough)
                }
            }
            if (item.reviewsCount > 0) Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(14.dp))
                Spacer(modifier = Modifier.width(4.dp))
                Text(text = String.format("%.1f", item.rating), fontSize = 13.sp, color = TextGray)
            }
        }
        Spacer(modifier = Modifier.width(8.dp))
        Box {
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(PrimaryOrange)
                    .clickable(onClick = onAdd),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Add, contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
            }
            if (inCart > 0) {
                Text(
                    text = "$inCart",
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    color = PrimaryOrange,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 6.dp, y = (-6).dp)
                        .size(18.dp)
                        .clip(CircleShape)
                        .background(Color.White)
                        .border(1.5.dp, PrimaryOrange, CircleShape)
                )
            }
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
            .size(44.dp)
            .shadow(4.dp, CircleShape)
            .clip(CircleShape)
            .background(Color.White)
            .clickable { onClick() },
        contentAlignment = Alignment.Center
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
    }
}

@Composable
fun InfoTabContent(restaurant: Restaurant, lang: AppLanguage) {
    val context = LocalContext.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (restaurant.address.isNotEmpty()) {
            InfoCard(
                icon = Icons.Default.Place,
                iconColor = PrimaryOrange,
                title = tr("restaurant_address_title"),
                mainText = restaurant.address,
                actionIcon = Icons.Default.ArrowOutward
            ) {
                val q = Uri.encode("${restaurant.address}, ${restaurant.city}")
                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://2gis.kz/search/$q")))
            }
        }
        restaurant.workingHoursDisplay?.let { hours ->
            InfoCard(
                icon = Icons.Default.Schedule,
                iconColor = Color(0xFF00BA88),
                title = tr("working_hours_title"),
                mainText = hours
            )
        }
        restaurant.loyalty?.let { rules ->
            InfoCard(
                icon = Icons.Default.CardGiftcard,
                iconColor = PrimaryOrange,
                title = tr("bonus_title"),
                mainText = bonusRulesText(rules)
            )
        }
        restaurant.phone?.takeIf { it.isNotBlank() }?.let { phone ->
            InfoCard(
                icon = Icons.Default.Phone,
                iconColor = Color(0xFF2F80ED),
                title = tr("contacts_title"),
                mainText = phone,
                actionIcon = Icons.Default.Call
            ) {
                context.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + phone.filter { it.isDigit() || it == '+' })))
            }
        }
    }
}

@Composable
fun InfoCard(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    iconColor: Color,
    title: String,
    mainText: String,
    actionIcon: androidx.compose.ui.graphics.vector.ImageVector? = null,
    onAction: (() -> Unit)? = null
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Color(0xFFF9FAFB))
            .border(1.dp, Color.Black.copy(alpha = 0.05f), RoundedCornerShape(16.dp))
            .padding(14.dp),
        verticalAlignment = Alignment.Top
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(iconColor.copy(alpha = 0.12f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(imageVector = icon, contentDescription = null, tint = iconColor, modifier = Modifier.size(20.dp))
        }
        Spacer(modifier = Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, fontSize = 12.sp, color = TextGray)
            Spacer(modifier = Modifier.height(3.dp))
            Text(text = mainText, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
        }
        if (actionIcon != null && onAction != null) {
            IconButton(onClick = onAction, modifier = Modifier.size(36.dp)) {
                Icon(imageVector = actionIcon, contentDescription = null, tint = iconColor)
            }
        }
    }
}
