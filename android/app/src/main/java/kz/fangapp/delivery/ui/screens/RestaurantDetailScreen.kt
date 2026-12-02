package kz.fangapp.delivery.ui.screens

import android.content.Intent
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
import kz.fangapp.delivery.data.repository.MockData
import kz.fangapp.delivery.data.state.*
import kz.fangapp.delivery.ui.theme.*

/** Cover image with a soft curved bottom edge */
private val CurvedBottomShape = GenericShape { size, _ ->
    val curve = 44f
    moveTo(0f, 0f)
    lineTo(size.width, 0f)
    lineTo(size.width, size.height - curve)
    quadraticBezierTo(size.width / 2f, size.height + curve * 0.6f, 0f, size.height - curve)
    close()
}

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
        MockData.categories.mapNotNull { cat ->
            val items = restaurant.menuItems.filter {
                it.categoryId == cat.id && (q.isEmpty() || it.name.contains(q, true) || it.description.contains(q, true))
            }
            if (items.isEmpty()) null else MenuSection(cat.id, cat.name, items)
        } + run {
            // Dishes whose category is not in the shared list
            val known = MockData.categories.map { it.id }.toSet()
            val rest = restaurant.menuItems.filter {
                it.categoryId !in known && (q.isEmpty() || it.name.contains(q, true))
            }
            if (rest.isEmpty()) emptyList() else listOf(MenuSection("other", tr("all_category"), rest))
        }
    }
    val recommended = remember(restaurant) {
        val popular = restaurant.menuItems.filter { it.isPopular }
        (popular.ifEmpty { restaurant.menuItems }).take(8)
    }
    val coverRes = remember(restaurant) {
        restaurant.bannerResName.takeIf { !it.startsWith("logo_") }
            ?: recommended.firstOrNull()?.imageResName
            ?: restaurant.menuItems.firstOrNull()?.imageResName
            ?: ""
    }

    // LazyColumn indexes: 0 hero, 1 header, 2 tabs, then menu content
    val fixedItems = 3
    val menuHeaderItems = (if (isSearchingMenu) 1 else 0) + (if (menuQuery.isBlank() && recommended.isNotEmpty()) 1 else 0)
    val chipsIndex = fixedItems + menuHeaderItems
    val sectionIndexes = remember(sections, chipsIndex) {
        var idx = chipsIndex + 1
        sections.associate { sec ->
            val start = idx
            idx += 1 + (sec.items.size + 1) / 2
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
            // Hero: cover photo + logo tile
            item {
                Box(modifier = Modifier.fillMaxWidth().height(264.dp)) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(230.dp)
                            .clip(CurvedBottomShape)
                            .background(Brush.verticalGradient(listOf(Color(0xFFFF8A50), PrimaryOrange)))
                    ) {
                        val coverId = rememberDrawableId(coverRes)
                        if (coverId != 0) {
                            Image(
                                painter = painterResource(coverId),
                                contentDescription = null,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize()
                            )
                        }
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .background(Brush.verticalGradient(0f to Color.Black.copy(alpha = 0.35f), 0.5f to Color.Transparent))
                        )
                    }
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomStart)
                            .padding(start = 20.dp)
                            .size(84.dp)
                            .shadow(8.dp, RoundedCornerShape(20.dp))
                            .clip(RoundedCornerShape(20.dp))
                            .background(Color.White),
                        contentAlignment = Alignment.Center
                    ) {
                        val logoId = rememberDrawableId(restaurant.imageResName)
                        if (logoId != 0) {
                            Image(
                                painter = painterResource(logoId),
                                contentDescription = null,
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.fillMaxSize().padding(10.dp)
                            )
                        } else {
                            Icon(Icons.Default.Restaurant, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(30.dp))
                        }
                    }
                }
            }

            // Title, delivery/pickup, stats, status
            item {
                Column(modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 14.dp, bottom = 18.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = restaurant.name,
                            fontSize = 28.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = TextDark,
                            maxLines = 2,
                            lineHeight = 32.sp,
                            modifier = Modifier.weight(1f)
                        )
                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(CircleShape)
                                .background(Color(0xFFF2F3F5))
                                .clickable { selectedTab = 2 },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Default.ChevronRight, contentDescription = null, tint = TextDark)
                        }
                    }
                    Spacer(modifier = Modifier.height(16.dp))

                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        OrderType.values().forEach { type ->
                            val isOn = orderType == type
                            Row(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(54.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (isOn) PrimaryOrangeLight else Color.White)
                                    .border(if (isOn) 2.dp else 1.5.dp, if (isOn) PrimaryOrange else DividerGray, RoundedCornerShape(14.dp))
                                    .clickable { CartManager.orderType.value = type }
                                    .padding(horizontal = 16.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(
                                    if (type == OrderType.DELIVERY) Icons.Outlined.DeliveryDining else Icons.Outlined.DirectionsWalk,
                                    contentDescription = null,
                                    tint = if (isOn) TextDark else TextGray,
                                    modifier = Modifier.size(20.dp)
                                )
                                Spacer(modifier = Modifier.width(10.dp))
                                Text(
                                    text = type.title,
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (isOn) TextDark else TextGray,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(18.dp))

                    Row(verticalAlignment = Alignment.Top) {
                        InfoStat(
                            icon = Icons.Default.ThumbUp,
                            tint = DiscountGreen,
                            title = "${Math.round(restaurant.rating / 5 * 100)}% (${restaurant.formattedReviewsCount})"
                        ) {
                            Text(
                                text = tr("reviews_link"),
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Bold,
                                color = PrimaryOrange,
                                textDecoration = TextDecoration.Underline,
                                modifier = Modifier.clickable { selectedTab = 1 }
                            )
                        }
                        InfoStat(icon = Icons.Default.Schedule, tint = RatingGold, title = restaurant.deliveryTimeDisplay) {
                            Text(
                                text = if (orderType == OrderType.DELIVERY) tr("delivery_time_label") else tr("order_type_pickup"),
                                fontSize = 13.sp,
                                color = TextGray
                            )
                        }
                        if (orderType == OrderType.DELIVERY) {
                            InfoStat(icon = Icons.Default.DeliveryDining, tint = PrimaryOrange, title = formatTenge(CartManager.deliveryFee.value)) {
                                Text(text = tr("delivery_fee"), fontSize = 13.sp, color = TextGray, maxLines = 1)
                            }
                        } else {
                            InfoStat(icon = Icons.Default.Place, tint = PrimaryOrange, title = null) {
                                Text(
                                    text = restaurant.address,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    color = TextGray,
                                    textAlign = TextAlign.Center,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                    Spacer(modifier = Modifier.height(16.dp))

                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = if (restaurant.isOpen) tr("open_badge_short") else tr("closed_badge"),
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .background(if (restaurant.isOpen) DiscountGreen else Color(0xFF8B6914))
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = "· ${restaurant.cuisineAndPriceDisplay}",
                            fontSize = 15.sp,
                            color = TextGray,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
            }

            // Tabs: Menu · Reviews · Info
            item {
                Column {
                    Row(
                        modifier = Modifier.padding(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(40.dp)
                    ) {
                        listOf("menu", "reviews", "info").forEachIndexed { index, key ->
                            val isSelected = selectedTab == index
                            Column(
                                modifier = Modifier.width(IntrinsicSize.Max).clickable { selectedTab = index },
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(
                                    text = tr(key),
                                    fontSize = 15.sp,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                                    color = if (isSelected) PrimaryOrange else TextGray
                                )
                                Spacer(modifier = Modifier.height(8.dp))
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(2.5.dp)
                                        .background(if (isSelected) PrimaryOrange else Color.Transparent)
                                )
                            }
                        }
                    }
                    HorizontalDivider(color = DividerGray)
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

                    if (menuQuery.isBlank() && recommended.isNotEmpty()) {
                        item {
                            Column(modifier = Modifier.padding(top = 18.dp)) {
                                Text(
                                    text = tr("recommended_for_you"),
                                    fontSize = 22.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = TextDark,
                                    modifier = Modifier.padding(horizontal = 20.dp)
                                )
                                Spacer(modifier = Modifier.height(12.dp))
                                LazyRow(
                                    contentPadding = PaddingValues(horizontal = 20.dp),
                                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    items(recommended, key = { it.id }) { dish ->
                                        DishCard(
                                            item = dish,
                                            modifier = Modifier.width(150.dp),
                                            onOpen = { openedItem = dish },
                                            onQuickAdd = { addQuick(dish) }
                                        )
                                    }
                                }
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
                                fontSize = 22.sp,
                                fontWeight = FontWeight.Bold,
                                color = TextDark,
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 12.dp)
                            )
                        }
                        sec.items.chunked(2).forEachIndexed { rowIdx, pair ->
                            item(key = "row_${sec.id}_$rowIdx") {
                                Row(
                                    modifier = Modifier.padding(horizontal = 20.dp).padding(bottom = 18.dp),
                                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    pair.forEach { dish ->
                                        DishCard(
                                            item = dish,
                                            modifier = Modifier.weight(1f),
                                            onOpen = { openedItem = dish },
                                            onQuickAdd = { addQuick(dish) }
                                        )
                                    }
                                    if (pair.size == 1) Spacer(modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }
                1 -> item {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(vertical = 32.dp, horizontal = 20.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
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

@Composable
private fun RowScope.InfoStat(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: Color,
    title: String?,
    footer: @Composable () -> Unit
) {
    Column(
        modifier = Modifier.weight(1f),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(
            modifier = Modifier.size(46.dp).clip(CircleShape).background(tint.copy(alpha = 0.14f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(22.dp))
        }
        if (title != null) {
            Text(text = title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = TextDark, maxLines = 1)
        }
        footer()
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
