package kz.fangapp.delivery.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.OpenInFull
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.launch
import kz.fangapp.delivery.data.model.*
import kz.fangapp.delivery.data.state.CartManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.theme.*

// Shared dish visuals

@Composable
fun rememberDrawableId(resName: String): Int {
    val context = LocalContext.current
    return remember(resName) {
        if (resName.isEmpty()) 0 else context.resources.getIdentifier(resName, "drawable", context.packageName)
    }
}

/** Dish photo filling its frame, or a warm gradient with an emoji when there is no image */
@Composable
fun DishImageTile(resName: String, modifier: Modifier = Modifier, cornerRadius: Dp = 18.dp) {
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(cornerRadius))
            .background(Brush.linearGradient(listOf(Color(0xFFFFE8DC), Color(0xFFFFF5EF)))),
        contentAlignment = Alignment.Center
    ) {
        if (resName.isNotEmpty()) {
            kz.fangapp.delivery.ui.components.CatalogImage(src = resName, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        } else {
            Text(text = "🍽", fontSize = 40.sp)
        }
    }
}

/** Menu grid card: square photo with a "+" button, name and price */
@Composable
fun DishCard(
    item: FoodMenuItem,
    modifier: Modifier = Modifier,
    onOpen: () -> Unit,
    onQuickAdd: () -> Unit
) {
    val inCart = CartManager.countFor(item.id)
    Column(modifier = modifier.clickable { onOpen() }) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
        ) {
            DishImageTile(resName = item.imageResName, modifier = Modifier.fillMaxSize())
            Box(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(8.dp)
                    .size(36.dp)
                    .shadow(4.dp, CircleShape)
                    .clip(CircleShape)
                    .background(if (inCart > 0) PrimaryOrange else Color.White)
                    .clickable { onQuickAdd() },
                contentAlignment = Alignment.Center
            ) {
                if (inCart > 0) {
                    Text(text = "$inCart", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White)
                } else {
                    Icon(Icons.Default.Add, contentDescription = null, tint = TextDark, modifier = Modifier.size(20.dp))
                }
            }
        }
        Spacer(modifier = Modifier.height(8.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                text = item.formattedPrice,
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = if (item.originalPrice != null) PrimaryOrange else TextDark
            )
            item.formattedOriginalPrice?.let {
                Spacer(modifier = Modifier.width(6.dp))
                Text(text = it, fontSize = 12.sp, color = TextGray, textDecoration = TextDecoration.LineThrough)
            }
            item.weight?.let {
                Spacer(modifier = Modifier.width(6.dp))
                Text(text = it, fontSize = 12.sp, color = TextGray, maxLines = 1)
            }
        }
        Spacer(modifier = Modifier.height(2.dp))
        Text(
            text = item.name,
            fontSize = 14.sp,
            color = TextDark,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            lineHeight = 18.sp
        )
    }
}

// Expanded dish card with personalization

@Composable
fun DishDetailSheet(
    item: FoodMenuItem,
    restaurant: Restaurant,
    onDismiss: () -> Unit,
    onAdded: (FoodMenuItem, Int) -> Unit
) {
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        DishDetailContent(item, restaurant, onDismiss, onAdded)
    }
}

@Composable
private fun DishDetailContent(
    item: FoodMenuItem,
    restaurant: Restaurant,
    onDismiss: () -> Unit,
    onAdded: (FoodMenuItem, Int) -> Unit
) {
    var shownItem by remember { mutableStateOf(item) }
    var quantity by remember { mutableIntStateOf(1) }
    /** groupId → chosen option ids */
    var selection by remember { mutableStateOf<Map<String, Set<String>>>(emptyMap()) }
    var highlightedGroup by remember { mutableStateOf<String?>(null) }
    var showFullImage by remember { mutableStateOf(false) }
    val groupOffsets = remember { mutableStateMapOf<String, Int>() }
    var titleBottom by remember { mutableIntStateOf(Int.MAX_VALUE) }

    val scroll = rememberScrollState()
    val scope = rememberCoroutineScope()
    val density = androidx.compose.ui.platform.LocalDensity.current

    val groups = remember(shownItem) { DishOptionsCatalog.groups(shownItem) }
    val selectedOptions = groups.flatMap { g ->
        g.options.filter { selection[g.id]?.contains(it.id) == true }.map { DishOptionsCatalog.select(it, g) }
    }
    val unitPrice = shownItem.price + selectedOptions.sumOf { it.price }
    val missingGroup = groups.firstOrNull { it.isRequired && selection[it.id].isNullOrEmpty() }
    val alsoOrdered = remember(shownItem) {
        val others = restaurant.menuItems.filter { it.id != shownItem.id }
        val popular = others.filter { it.isPopular }
        (if (popular.isEmpty()) others else popular + others.filter { !it.isPopular }).take(8)
    }
    // Compact title once the big title scrolls under the close button
    val showCompactTitle = with(density) { titleBottom - scroll.value < 80.dp.toPx() }

    fun toggle(option: DishOption, group: DishOptionGroup) {
        val chosen = (selection[group.id] ?: emptySet()).toMutableSet()
        when (group.kind) {
            Kind.Single -> { chosen.clear(); chosen.add(option.id) }
            else -> if (option.id in chosen) chosen.remove(option.id)
            else if (chosen.size < group.maxSelection) chosen.add(option.id)
        }
        selection = selection + (group.id to chosen)
        if (highlightedGroup == group.id) highlightedGroup = null
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.White)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(scroll)
                .padding(bottom = 110.dp)
        ) {
            // Image
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(340.dp)
            ) {
                DishImageTile(resName = shownItem.imageResName, modifier = Modifier.fillMaxSize(), cornerRadius = 0.dp)
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomEnd)
                        .padding(16.dp)
                        .size(44.dp)
                        .shadow(3.dp, CircleShape)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.95f))
                        .clickable { showFullImage = true },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.OpenInFull, contentDescription = null, tint = TextDark, modifier = Modifier.size(18.dp))
                }
            }

            // Name, price, description
            Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 18.dp)) {
                Text(
                    text = shownItem.name,
                    fontSize = 26.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = TextDark,
                    lineHeight = 31.sp,
                    modifier = Modifier.onGloballyPositioned { titleBottom = (it.positionInParent().y + it.size.height).toInt() + with(density) { 358.dp.roundToPx() } }
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = shownItem.formattedPrice,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = if (shownItem.originalPrice != null) PrimaryOrange else TextDark
                    )
                    shownItem.formattedOriginalPrice?.let {
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(text = it, fontSize = 15.sp, color = TextGray, textDecoration = TextDecoration.LineThrough)
                    }
                }
                if (shownItem.description.isNotBlank()) {
                    Spacer(modifier = Modifier.height(10.dp))
                    Text(text = shownItem.description, fontSize = 15.sp, color = TextGray, lineHeight = 21.sp)
                }
                Spacer(modifier = Modifier.height(12.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (shownItem.reviewsCount > 0) {
                        Icon(Icons.Default.Star, contentDescription = null, tint = RatingGold, modifier = Modifier.size(15.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text(
                            text = "${String.format("%.1f", shownItem.rating)} (${shownItem.reviewsCount})",
                            fontSize = 13.sp, fontWeight = FontWeight.Medium, color = TextDark
                        )
                        Spacer(modifier = Modifier.width(14.dp))
                    }
                    shownItem.preparationTime?.let {
                        Icon(Icons.Default.Schedule, contentDescription = null, tint = TextGray, modifier = Modifier.size(15.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text(text = "$it ${tr("min_short")}", fontSize = 13.sp, color = TextGray)
                    }
                }
            }

            if (groups.isNotEmpty()) {
                QuickPersonalization(
                    item = shownItem,
                    groups = groups,
                    selection = selection,
                    onToggle = { preset ->
                        selection = preset
                        highlightedGroup = null
                    }
                )
                groups.forEach { group ->
                    Box(modifier = Modifier.onGloballyPositioned {
                        groupOffsets[group.id] = it.positionInParent().y.toInt()
                    }) {
                        OptionGroupView(
                            group = group,
                            chosen = selection[group.id] ?: emptySet(),
                            isMissing = highlightedGroup == group.id,
                            onToggle = { toggle(it, group) }
                        )
                    }
                }
            }

            // Quantity
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 18.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(text = tr("quantity"), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = TextDark)
                Spacer(modifier = Modifier.weight(1f))
                StepperButton(Icons.Default.Remove, enabled = quantity > 1) { quantity-- }
                Text(
                    text = "$quantity",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextDark,
                    modifier = Modifier.padding(horizontal = 18.dp)
                )
                StepperButton(Icons.Default.Add, enabled = quantity < 99) { quantity++ }
            }

            // Often ordered together
            if (alsoOrdered.isNotEmpty()) {
                HorizontalDivider(color = DividerGray, modifier = Modifier.padding(horizontal = 20.dp))
                Text(
                    text = tr("also_ordered"),
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextDark,
                    modifier = Modifier.padding(start = 20.dp, top = 18.dp, bottom = 12.dp)
                )
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(alsoOrdered, key = { it.id }) { other ->
                        DishCard(
                            item = other,
                            modifier = Modifier.width(140.dp),
                            onOpen = {
                                shownItem = other
                                quantity = 1
                                selection = emptyMap()
                                highlightedGroup = null
                                scope.launch { scroll.animateScrollTo(0) }
                            },
                            onQuickAdd = {
                                CartManager.addItem(other, restaurant)
                                onAdded(other, 1)
                            }
                        )
                    }
                }
            }
        }

        // Close button + compact title
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(if (showCompactTitle) Color.White else Color.Transparent)
                .statusBarsPadding()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .shadow(if (showCompactTitle) 0.dp else 3.dp, CircleShape)
                    .clip(CircleShape)
                    .background(Color.White)
                    .border(1.dp, Color.Black.copy(alpha = 0.08f), CircleShape)
                    .clickable { onDismiss() },
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Close, contentDescription = null, tint = TextDark, modifier = Modifier.size(20.dp))
            }
            AnimatedVisibility(visible = showCompactTitle, enter = fadeIn(), exit = fadeOut()) {
                Text(
                    text = shownItem.name,
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextDark,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(start = 12.dp)
                )
            }
        }

        // Bottom "Add N for X" button
        Box(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .background(Color.White)
                .navigationBarsPadding()
                .padding(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 20.dp)
        ) {
            val label = missingGroup?.let { String.format(tr("choose_option_group"), it.title.lowercase()) }
                ?: String.format(tr("add_n_for"), quantity, formatTenge(unitPrice * quantity))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(56.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(if (missingGroup != null) TextDark else PrimaryOrange)
                    .clickable {
                        val missing = missingGroup
                        if (missing != null) {
                            // Show which required group is still empty
                            highlightedGroup = missing.id
                            val y = groupOffsets[missing.id]
                            if (y != null) scope.launch {
                                scroll.animateScrollTo((y - with(density) { 90.dp.roundToPx() }).coerceAtLeast(0))
                            }
                        } else {
                            CartManager.addItem(shownItem, restaurant, quantity, selectedOptions)
                            onAdded(shownItem, quantity)
                            onDismiss()
                        }
                    },
                contentAlignment = Alignment.Center
            ) {
                Text(text = label, fontSize = 17.sp, fontWeight = FontWeight.Bold, color = Color.White)
            }
        }
    }

    if (showFullImage) {
        Dialog(
            onDismissRequest = { showFullImage = false },
            properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black)
                    .clickable { showFullImage = false },
                contentAlignment = Alignment.Center
            ) {
                if (shownItem.imageResName.isNotEmpty()) {
                    kz.fangapp.delivery.ui.components.CatalogImage(
                        src = shownItem.imageResName,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
                Box(
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .statusBarsPadding()
                        .padding(16.dp)
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.2f)),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.Close, contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                }
            }
        }
    }
}

@Composable
private fun QuickPersonalization(
    item: FoodMenuItem,
    groups: List<DishOptionGroup>,
    selection: Map<String, Set<String>>,
    onToggle: (Map<String, Set<String>>) -> Unit
) {
    val preset = remember(item) { DishOptionsCatalog.popularPreset(item) }
    if (preset.isEmpty()) return
    val presetNames = groups.flatMap { g -> g.options.filter { preset[g.id]?.contains(it.id) == true }.map { it.name } }
    val isOn = selection.filterValues { it.isNotEmpty() } == preset
    val orderedBy = maxOf(10, (item.reviewsCount / 10) / 10 * 10)

    Column(modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 6.dp, bottom = 8.dp)) {
        Text(text = tr("quick_personalization"), fontSize = 22.sp, fontWeight = FontWeight.Bold, color = TextDark)
        Spacer(modifier = Modifier.height(4.dp))
        Text(text = tr("quick_personalization_sub"), fontSize = 14.sp, color = TextGray)
        Spacer(modifier = Modifier.height(12.dp))
        Column(
            modifier = Modifier
                .width(250.dp)
                .heightIn(min = 120.dp)
                .clip(RoundedCornerShape(14.dp))
                .border(if (isOn) 2.dp else 1.dp, if (isOn) PrimaryOrange else Color.Black.copy(alpha = 0.15f), RoundedCornerShape(14.dp))
                .clickable { onToggle(if (isOn) emptyMap() else preset) }
                .padding(16.dp)
        ) {
            Row(verticalAlignment = Alignment.Top) {
                Text(
                    text = String.format(tr("ordered_by_users"), orderedBy),
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextDark,
                    modifier = Modifier.weight(1f)
                )
                RadioMark(isOn)
            }
            Spacer(modifier = Modifier.height(10.dp))
            presetNames.forEach { Text(text = "– $it", fontSize = 13.sp, color = TextGray) }
        }
    }
}

@Composable
private fun OptionGroupView(
    group: DishOptionGroup,
    chosen: Set<String>,
    isMissing: Boolean,
    onToggle: (DishOption) -> Unit
) {
    Column(modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 14.dp)) {
        Row(verticalAlignment = Alignment.Top, modifier = Modifier.padding(bottom = 6.dp)) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = group.title, fontSize = 22.sp, fontWeight = FontWeight.Bold, color = TextDark)
                Spacer(modifier = Modifier.height(4.dp))
                Text(text = group.hint, fontSize = 14.sp, color = if (isMissing) PrimaryOrange else TextGray)
            }
            if (group.isRequired) {
                Text(
                    text = tr("option_required"),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = if (isMissing) Color.White else TextDark,
                    modifier = Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(if (isMissing) PrimaryOrange else Color(0xFFF2F3F5))
                        .padding(horizontal = 8.dp, vertical = 5.dp)
                )
            }
        }
        group.options.forEach { option ->
            val isOn = option.id in chosen
            val limitReached = !isOn && group.kind != Kind.Single && chosen.size >= group.maxSelection
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable(enabled = !limitReached) { onToggle(option) }
                    .padding(vertical = 13.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = if (group.kind == Kind.Remove) "${tr("option_without")} ${option.name.lowercase()}" else option.name,
                    fontSize = 17.sp,
                    color = if (limitReached) TextMuted else TextDark,
                    modifier = Modifier.weight(1f)
                )
                if (option.price > 0) {
                    Text(text = "+${formatTenge(option.price)}", fontSize = 15.sp, color = TextGray)
                    Spacer(modifier = Modifier.width(12.dp))
                }
                if (group.kind == Kind.Single) RadioMark(isOn) else CheckMark(isOn)
            }
        }
    }
}

@Composable
private fun RadioMark(isOn: Boolean) {
    Box(
        modifier = Modifier
            .size(26.dp)
            .border(2.dp, if (isOn) PrimaryOrange else TextMuted, CircleShape),
        contentAlignment = Alignment.Center
    ) {
        if (isOn) Box(modifier = Modifier.size(14.dp).clip(CircleShape).background(PrimaryOrange))
    }
}

@Composable
private fun CheckMark(isOn: Boolean) {
    Box(
        modifier = Modifier
            .size(26.dp)
            .clip(RoundedCornerShape(7.dp))
            .background(if (isOn) PrimaryOrange else Color.Transparent)
            .border(2.dp, if (isOn) PrimaryOrange else TextMuted, RoundedCornerShape(7.dp)),
        contentAlignment = Alignment.Center
    ) {
        if (isOn) Icon(Icons.Default.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
    }
}

@Composable
private fun StepperButton(icon: androidx.compose.ui.graphics.vector.ImageVector, enabled: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .size(40.dp)
            .clip(CircleShape)
            .background(Color(0xFFF2F3F5))
            .clickable(enabled = enabled) { onClick() },
        contentAlignment = Alignment.Center
    ) {
        Icon(icon, contentDescription = null, tint = if (enabled) TextDark else TextMuted, modifier = Modifier.size(20.dp))
    }
}
