package kz.fangapp.delivery.data.state

import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import kz.fangapp.delivery.data.model.CartItem
import kz.fangapp.delivery.data.model.FoodMenuItem
import kz.fangapp.delivery.data.model.Restaurant
import kz.fangapp.delivery.data.repository.MockData

object CartManager {
    val items = mutableStateListOf<CartItem>()
    var deliveryFee = mutableStateOf(700.0)
    var fixedDiscount = mutableStateOf(1000.0)
    var activeRestaurantId = mutableStateOf("rest_bk")
    var activeRestaurantName = mutableStateOf("The Burger King")

    init {
        populateInitialMockCart()
    }

    fun populateInitialMockCart() {
        items.clear()
        val burger = MockData.burgerKingMenu.firstOrNull() ?: return
        items.add(CartItem(menuItem = burger, quantity = 1, restaurantId = "rest_bk", restaurantName = "The Burger King"))
        items.add(CartItem(menuItem = burger, quantity = 1, restaurantId = "rest_bk", restaurantName = "The Burger King"))
        items.add(CartItem(menuItem = burger, quantity = 1, restaurantId = "rest_bk", restaurantName = "The Burger King"))
        activeRestaurantId.value = "rest_bk"
        activeRestaurantName.value = "The Burger King"
        deliveryFee.value = 700.0
        fixedDiscount.value = 1000.0
    }

    val subtotal: Double
        get() = items.sumOf { it.menuItem.price * it.quantity }

    val discount: Double
        get() = if (items.isNotEmpty()) fixedDiscount.value else 0.0

    val total: Double
        get() {
            if (items.isEmpty()) return 0.0
            return maxOf(0.0, subtotal + deliveryFee.value - discount)
        }

    val totalItemCount: Int
        get() = items.sumOf { it.quantity }

    fun addItem(menuItem: FoodMenuItem, restaurant: Restaurant) {
        if (activeRestaurantId.value != restaurant.id && items.isNotEmpty()) {
            items.clear()
        }
        activeRestaurantId.value = restaurant.id
        activeRestaurantName.value = restaurant.name

        val existing = items.indexOfFirst { it.menuItem.id == menuItem.id }
        if (existing >= 0) {
            val item = items[existing]
            items[existing] = item.copy(quantity = item.quantity + 1)
        } else {
            items.add(CartItem(menuItem = menuItem, quantity = 1, restaurantId = restaurant.id, restaurantName = restaurant.name))
        }
    }

    fun increment(item: CartItem) {
        val index = items.indexOfFirst { it.id == item.id }
        if (index >= 0) {
            items[index] = items[index].copy(quantity = items[index].quantity + 1)
        }
    }

    fun decrement(item: CartItem) {
        val index = items.indexOfFirst { it.id == item.id }
        if (index >= 0) {
            if (items[index].quantity > 1) {
                items[index] = items[index].copy(quantity = items[index].quantity - 1)
            } else {
                items.removeAt(index)
            }
        }
    }

    fun removeItem(id: String) {
        items.removeAll { it.id == id }
    }

    fun clearCart() {
        items.clear()
    }
}

object FavoritesManager {
    val favoriteRestaurantIds = mutableStateListOf<String>("rest_bk")

    fun toggleFavorite(restaurantId: String) {
        if (favoriteRestaurantIds.contains(restaurantId)) {
            favoriteRestaurantIds.remove(restaurantId)
        } else {
            favoriteRestaurantIds.add(restaurantId)
        }
    }

    fun isFavorite(restaurantId: String): Boolean = favoriteRestaurantIds.contains(restaurantId)
}

object LocationManager {
    var selectedAddress = mutableStateOf("Алматы, пр. Достык, 148")
    var label = mutableStateOf("Дом")
    var shortDisplay = mutableStateOf("Алматы, Медеу")

    val savedAddresses = listOf(
        Pair("Дом", "Алматы, пр. Достык, 148"),
        Pair("Работа", "Алматы, пр. Аль-Фараби, 77/7"),
        Pair("Другое", "Алматы, ул. Розыбакиева, 247")
    )

    fun selectAddress(lbl: String, addr: String) {
        label.value = lbl
        selectedAddress.value = addr
        shortDisplay.value = addr.split(",").firstOrNull() ?: addr
    }
}
