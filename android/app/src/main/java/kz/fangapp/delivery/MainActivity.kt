package kz.fangapp.delivery

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.ShoppingCart
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.ShoppingCart
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.state.AuthManager
import kz.fangapp.delivery.data.state.CartManager
import kz.fangapp.delivery.data.state.CatalogStore
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.LoyaltyManager
import kz.fangapp.delivery.data.state.SavedCardsManager
import kz.fangapp.delivery.data.state.tr
import kz.fangapp.delivery.ui.screens.*
import kz.fangapp.delivery.ui.theme.*

enum class AppTab(val key: String) {
    HOME("tab_home"),
    SEARCH("tab_search"),
    FAVORITES("tab_favorites"),
    CART("tab_cart"),
    PROFILE("tab_profile")
}

sealed class ScreenDestination {
    object Main : ScreenDestination()
    data class RestaurantDetail(val restaurant: Restaurant) : ScreenDestination()
    object Checkout : ScreenDestination()
    object PaymentMethods : ScreenDestination()
    object Bonuses : ScreenDestination()
    /** Map address picker; returns to [back] when closed */
    data class MapPicker(val back: ScreenDestination) : ScreenDestination()
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SavedCardsManager.init(this)
        AuthManager.init(this)
        CatalogStore.init(this)
        LoyaltyManager.init(this)
        lifecycleScope.launch {
            CatalogStore.refresh()
            LoyaltyManager.refresh()
        }
        setContent {
            FangDeliveryTheme {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = BackgroundLight
                ) {
                    if (AuthManager.user == null) AuthScreen() else FangAppRoot()
                }
            }
        }
    }
}

@Composable
fun FangAppRoot() {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    var currentTab by remember { mutableStateOf(AppTab.HOME) }
    var destination by remember { mutableStateOf<ScreenDestination>(ScreenDestination.Main) }

    // Handle back button on Android
    BackHandler(enabled = destination !is ScreenDestination.Main) {
        destination = (destination as? ScreenDestination.MapPicker)?.back ?: ScreenDestination.Main
    }

    Scaffold(
        bottomBar = {
            if (destination !is ScreenDestination.MapPicker) FangBottomNavigationBar(
                currentTab = currentTab,
                onTabSelected = { tab ->
                    currentTab = tab
                    // If returning to main tabs from a subscreen, reset destination
                    destination = ScreenDestination.Main
                }
            )
        }
    ) { innerPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(bottom = innerPadding.calculateBottomPadding())
        ) {
            when (val dest = destination) {
                is ScreenDestination.RestaurantDetail -> {
                    RestaurantDetailScreen(
                        restaurant = dest.restaurant,
                        onBack = { destination = ScreenDestination.Main },
                        onViewCart = {
                            currentTab = AppTab.CART
                            destination = ScreenDestination.Main
                        }
                    )
                }
                is ScreenDestination.Checkout -> {
                    CheckoutScreen(
                        onBack = {
                            destination = ScreenDestination.Main
                            currentTab = AppTab.CART
                        },
                        onOrderPlaced = {
                            destination = ScreenDestination.Main
                            currentTab = AppTab.HOME
                        },
                        onChangeAddress = {
                            destination = ScreenDestination.MapPicker(back = ScreenDestination.Checkout)
                        }
                    )
                }
                is ScreenDestination.PaymentMethods -> {
                    PaymentMethodsScreen(onBack = { destination = ScreenDestination.Main })
                }
                is ScreenDestination.Bonuses -> {
                    BonusesScreen(onBack = { destination = ScreenDestination.Main })
                }
                is ScreenDestination.MapPicker -> {
                    MapAddressPicker(
                        onCancel = { destination = dest.back },
                        onConfirmed = { destination = dest.back }
                    )
                }
                is ScreenDestination.Main -> {
                    when (currentTab) {
                        AppTab.HOME -> {
                            HomeScreen(
                                onNavigateToSearch = { currentTab = AppTab.SEARCH },
                                onPickAddress = { destination = ScreenDestination.MapPicker(back = ScreenDestination.Main) },
                                onSelectRestaurant = { restaurant ->
                                    destination = ScreenDestination.RestaurantDetail(restaurant)
                                }
                            )
                        }
                        AppTab.SEARCH -> {
                            SearchDiscoveryScreen(
                                onSelectRestaurant = { restaurant ->
                                    destination = ScreenDestination.RestaurantDetail(restaurant)
                                }
                            )
                        }
                        AppTab.FAVORITES -> {
                            FavoritesScreen(
                                onSelectRestaurant = { restaurant ->
                                    destination = ScreenDestination.RestaurantDetail(restaurant)
                                }
                            )
                        }
                        AppTab.CART -> {
                            CartScreen(
                                onProceedToCheckout = {
                                    destination = ScreenDestination.Checkout
                                },
                                onExploreFood = {
                                    currentTab = AppTab.HOME
                                }
                            )
                        }
                        AppTab.PROFILE -> {
                            ProfileScreen(
                                onOpenPaymentMethods = { destination = ScreenDestination.PaymentMethods },
                                onOpenBonuses = { destination = ScreenDestination.Bonuses },
                                onPickAddress = { destination = ScreenDestination.MapPicker(back = ScreenDestination.Main) }
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun FangBottomNavigationBar(
    currentTab: AppTab,
    onTabSelected: (AppTab) -> Unit
) {
    val lang by LocalizationManager.currentLanguage.collectAsState()
    val cartCount = CartManager.totalItemCount

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(10.dp, RoundedCornerShape(topStart = 20.dp, topEnd = 20.dp)),
        color = CardWhite,
        shape = RoundedCornerShape(topStart = 20.dp, topEnd = 20.dp)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(vertical = 8.dp, horizontal = 12.dp),
            horizontalArrangement = Arrangement.SpaceAround,
            verticalAlignment = Alignment.CenterVertically
        ) {
            BottomNavItem(
                title = tr("tab_home"),
                activeIcon = Icons.Filled.Home,
                inactiveIcon = Icons.Outlined.Home,
                isSelected = currentTab == AppTab.HOME,
                onClick = { onTabSelected(AppTab.HOME) }
            )

            BottomNavItem(
                title = tr("tab_search"),
                activeIcon = Icons.Filled.Search,
                inactiveIcon = Icons.Outlined.Search,
                isSelected = currentTab == AppTab.SEARCH,
                onClick = { onTabSelected(AppTab.SEARCH) }
            )

            BottomNavItem(
                title = tr("tab_favorites"),
                activeIcon = Icons.Filled.Favorite,
                inactiveIcon = Icons.Outlined.FavoriteBorder,
                isSelected = currentTab == AppTab.FAVORITES,
                onClick = { onTabSelected(AppTab.FAVORITES) }
            )

            BottomNavItem(
                title = tr("tab_cart"),
                activeIcon = Icons.Filled.ShoppingCart,
                inactiveIcon = Icons.Outlined.ShoppingCart,
                isSelected = currentTab == AppTab.CART,
                badgeCount = cartCount,
                onClick = { onTabSelected(AppTab.CART) }
            )

            BottomNavItem(
                title = tr("tab_profile"),
                activeIcon = Icons.Filled.Person,
                inactiveIcon = Icons.Outlined.Person,
                isSelected = currentTab == AppTab.PROFILE,
                onClick = { onTabSelected(AppTab.PROFILE) }
            )
        }
    }
}

@Composable
private fun BottomNavItem(
    title: String,
    activeIcon: ImageVector,
    inactiveIcon: ImageVector,
    isSelected: Boolean,
    badgeCount: Int = 0,
    onClick: () -> Unit
) {
    val interactionSource = remember { MutableInteractionSource() }
    val activeColor = PrimaryOrange
    val inactiveColor = TextGray

    Column(
        modifier = Modifier
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                onClick = onClick
            )
            .padding(horizontal = 10.dp, vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Box(contentAlignment = Alignment.TopEnd) {
            Icon(
                imageVector = if (isSelected) activeIcon else inactiveIcon,
                contentDescription = title,
                tint = if (isSelected) activeColor else inactiveColor,
                modifier = Modifier.size(24.dp)
            )

            if (badgeCount > 0) {
                Box(
                    modifier = Modifier
                        .offset(x = 8.dp, y = (-4).dp)
                        .size(16.dp)
                        .clip(CircleShape)
                        .background(PrimaryOrange),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = if (badgeCount > 9) "9+" else "$badgeCount",
                        color = Color.White,
                        fontSize = 9.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(4.dp))

        Text(
            text = title,
            fontSize = 11.sp,
            fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Normal,
            color = if (isSelected) activeColor else inactiveColor
        )
    }
}
