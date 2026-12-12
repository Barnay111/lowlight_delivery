package kz.fangapp.delivery.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.state.AppLanguage
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.ui.theme.*

/** Logos are shown whole on a dark tile; photos are cropped. Works for URLs and drawable names. */
fun isLogoImage(src: String): Boolean = src.substringAfterLast('/').startsWith("logo_")

/**
 * Catalog image: a URL from the backend (venue/dish photos) is loaded over the network and cached;
 * anything else is treated as a bundled drawable name (UI artwork such as the promo banner).
 */
@Composable
fun CatalogImage(src: String, modifier: Modifier = Modifier, contentScale: ContentScale = ContentScale.Crop) {
    if (src.startsWith("http")) {
        coil.compose.AsyncImage(model = src, contentDescription = null, contentScale = contentScale, modifier = modifier)
    } else if (src.isNotEmpty()) {
        val context = LocalContext.current
        val resId = remember(src) { context.resources.getIdentifier(src, "drawable", context.packageName) }
        if (resId != 0) Image(painter = painterResource(id = resId), contentDescription = null, contentScale = contentScale, modifier = modifier)
    }
}

@Composable
fun FoodVisualView(
    resName: String,
    size: Dp = 76.dp,
    modifier: Modifier = Modifier
) {
    val isLogo = isLogoImage(resName)

    Box(
        modifier = modifier
            .size(size)
            .shadow(4.dp, RoundedCornerShape(14.dp))
            .clip(RoundedCornerShape(14.dp))
            .background(if (isLogo) DarkSurface else CardWhite)
            .border(0.8.dp, Color.Black.copy(alpha = 0.06f), RoundedCornerShape(14.dp)),
        contentAlignment = Alignment.Center
    ) {
        if (resName.isNotEmpty()) {
            CatalogImage(
                src = resName,
                contentScale = if (isLogo) ContentScale.Fit else ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .padding(if (isLogo) 10.dp else 0.dp)
            )
        } else {
            Text(text = "🍔", fontSize = (size.value * 0.4).sp)
        }
    }
}


@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SearchBarView(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    onSearchClick: (() -> Unit)? = null
) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .shadow(2.dp, CircleShape)
            .clip(CircleShape)
            .background(CardWhite)
            .border(1.dp, Color.Black.copy(alpha = 0.06f), CircleShape)
            .clickable(enabled = onSearchClick != null) { onSearchClick?.invoke() }
            .padding(horizontal = 16.dp, vertical = 12.dp),
        contentAlignment = Alignment.CenterStart
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth()
        ) {
            Icon(
                imageVector = Icons.Default.Search,
                contentDescription = null,
                tint = TextGray,
                modifier = Modifier.size(20.dp)
            )
            Spacer(modifier = Modifier.width(10.dp))
            if (onSearchClick != null) {
                Text(
                    text = if (query.isEmpty()) placeholder else query,
                    color = if (query.isEmpty()) TextGray else TextDark,
                    fontSize = 14.sp
                )
            } else {
                androidx.compose.foundation.text.BasicTextField(
                    value = query,
                    onValueChange = onQueryChange,
                    modifier = Modifier.weight(1f),
                    textStyle = androidx.compose.ui.text.TextStyle(fontSize = 14.sp, color = TextDark),
                    decorationBox = { innerTextField ->
                        if (query.isEmpty()) {
                            Text(text = placeholder, color = TextGray, fontSize = 14.sp)
                        }
                        innerTextField()
                    }
                )
                if (query.isNotEmpty()) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = null,
                        tint = TextGray,
                        modifier = Modifier
                            .size(18.dp)
                            .clickable { onQueryChange("") }
                    )
                }
            }
        }
    }
}

@Composable
fun QuantityStepper(
    quantity: Int,
    onIncrement: () -> Unit,
    onDecrement: () -> Unit,
    modifier: Modifier = Modifier
) {
    Row(
        modifier = modifier
            .border(1.dp, Color.Black.copy(alpha = 0.08f), CircleShape)
            .clip(CircleShape)
            .background(CardWhite)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = "–",
            fontSize = 16.sp,
            fontWeight = FontWeight.Medium,
            color = TextGray,
            modifier = Modifier
                .clickable { onDecrement() }
                .padding(horizontal = 6.dp)
        )
        Text(
            text = "$quantity",
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
            color = TextDark,
            modifier = Modifier.padding(horizontal = 6.dp)
        )
        Text(
            text = "+",
            fontSize = 16.sp,
            fontWeight = FontWeight.Bold,
            color = PrimaryOrange,
            modifier = Modifier
                .clickable { onIncrement() }
                .padding(horizontal = 6.dp)
        )
    }
}

@Composable
fun StepProgressBar(
    currentStep: Int,
    step1Title: String,
    step2Title: String,
    step3Title: String,
    modifier: Modifier = Modifier
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        StepNode(1, step1Title, isActive = currentStep == 1, isCompleted = currentStep > 1)
        DashSeparator(isPassed = currentStep >= 2)
        StepNode(2, step2Title, isActive = currentStep == 2, isCompleted = currentStep > 2)
        DashSeparator(isPassed = currentStep >= 3)
        StepNode(3, step3Title, isActive = currentStep == 3, isCompleted = false)
    }
}

@Composable
private fun StepNode(number: Int, title: String, isActive: Boolean, isCompleted: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .size(24.dp)
                .clip(CircleShape)
                .background(if (isActive) PrimaryOrange else (if (isCompleted) PrimaryOrange.copy(alpha = 0.15f) else Color.White))
                .border(1.2.dp, if (isActive) PrimaryOrange else TextMuted, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            if (isCompleted) {
                Icon(Icons.Default.Check, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(14.dp))
            } else {
                Text(
                    text = "$number",
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = if (isActive) Color.White else TextGray
                )
            }
        }
        Spacer(modifier = Modifier.width(6.dp))
        Text(
            text = title,
            fontSize = 13.sp,
            fontWeight = if (isActive) FontWeight.SemiBold else FontWeight.Normal,
            color = if (isActive) TextDark else TextGray
        )
    }
}

@Composable
private fun DashSeparator(isPassed: Boolean) {
    Box(
        modifier = Modifier
            .padding(horizontal = 6.dp)
            .width(20.dp)
            .height(1.dp)
            .background(if (isPassed) PrimaryOrange.copy(alpha = 0.5f) else TextMuted.copy(alpha = 0.4f))
    )
}

@Composable
fun LanguageDropdownPill(
    modifier: Modifier = Modifier
) {
    var expanded by remember { mutableStateOf(false) }
    val currentLang by LocalizationManager.currentLanguage.collectAsState()

    Box(modifier = modifier) {
        Row(
            modifier = Modifier
                .shadow(2.dp, CircleShape)
                .clip(CircleShape)
                .background(CardWhite)
                .clickable { expanded = true }
                .padding(horizontal = 10.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(text = currentLang.flag, fontSize = 14.sp)
            Spacer(modifier = Modifier.width(4.dp))
            Text(
                text = currentLang.code.uppercase(),
                fontSize = 12.sp,
                fontWeight = FontWeight.Bold,
                color = TextDark
            )
            Spacer(modifier = Modifier.width(2.dp))
            Icon(
                imageVector = Icons.Default.KeyboardArrowDown,
                contentDescription = null,
                tint = TextGray,
                modifier = Modifier.size(14.dp)
            )
        }

        DropdownMenu(
            expanded = expanded,
            onDismissRequest = { expanded = false }
        ) {
            AppLanguage.values().forEach { lang ->
                DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(text = "${lang.flag} ${lang.title}", fontSize = 14.sp)
                            if (currentLang == lang) {
                                Spacer(modifier = Modifier.width(8.dp))
                                Icon(Icons.Default.Check, contentDescription = null, tint = PrimaryOrange, modifier = Modifier.size(16.dp))
                            }
                        }
                    },
                    onClick = {
                        LocalizationManager.setLanguage(lang)
                        expanded = false
                    }
                )
            }
        }
    }
}
