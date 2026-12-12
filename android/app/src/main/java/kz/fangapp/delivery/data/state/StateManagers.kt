package kz.fangapp.delivery.data.state

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import kz.fangapp.delivery.data.model.CartItem
import kz.fangapp.delivery.data.model.DishOptionsCatalog
import kz.fangapp.delivery.data.model.SavedCard
import kz.fangapp.delivery.data.model.SelectedDishOption
import org.json.JSONArray
import org.json.JSONObject
import kz.fangapp.delivery.data.model.FoodMenuItem
import kz.fangapp.delivery.data.model.Restaurant

enum class OrderType(val key: String) {
    DELIVERY("order_type_delivery"),
    PICKUP("order_type_pickup");

    val title: String get() = tr(key)
}

object CartManager {
    val items = mutableStateListOf<CartItem>()
    var orderType = mutableStateOf(OrderType.DELIVERY)
    var deliveryFee = mutableStateOf(700.0)
    /** Surcharge for a small basket (priced by the server with the delivery) */
    var smallOrderFee = mutableStateOf(0.0)
    var fixedDiscount = mutableStateOf(1000.0)
    var activeRestaurantId = mutableStateOf("rest_bk")
    var activeRestaurantName = mutableStateOf("The Burger King")
    /** Pay part of the order with this venue's bonuses (as much as the venue allows) */
    var useBonuses = mutableStateOf(false)

    val subtotal: Double
        get() = items.sumOf { it.totalItemPrice }

    val discount: Double
        get() = if (items.isNotEmpty()) fixedDiscount.value else 0.0

    val total: Double
        get() {
            if (items.isEmpty()) return 0.0
            return maxOf(0.0, subtotal + deliveryFee.value + smallOrderFee.value - discount)
        }

    val activeRestaurant: Restaurant?
        get() = CatalogStore.restaurant(activeRestaurantId.value)

    /** Bonuses taken off this order; 0 unless the client switched them on */
    val bonusToSpend: Double
        get() {
            if (!useBonuses.value || items.isEmpty()) return 0.0
            val restaurant = activeRestaurant ?: return 0.0
            return LoyaltyManager.maxRedeemable(restaurant, subtotal)
        }

    /** Bonuses this order will earn after delivery (on the food actually paid for, as the server counts) */
    val bonusToEarn: Double
        get() {
            if (items.isEmpty()) return 0.0
            val rules = activeRestaurant?.loyalty ?: return 0.0
            return rules.bonusToEarn(subtotal, bonusToSpend)
        }

    /** What the client pays: total minus bonuses */
    val totalToPay: Double
        get() = maxOf(0.0, total - bonusToSpend)

    val totalItemCount: Int
        get() = items.sumOf { it.quantity }

    /** Adds a dish. Without explicit [options] the default choice of required groups is used. */
    fun addItem(
        menuItem: FoodMenuItem,
        restaurant: Restaurant,
        quantity: Int = 1,
        options: List<SelectedDishOption>? = null
    ) {
        if (activeRestaurantId.value != restaurant.id && items.isNotEmpty()) {
            items.clear()
            useBonuses.value = false
        }
        activeRestaurantId.value = restaurant.id
        activeRestaurantName.value = restaurant.name
        if (items.isEmpty()) { // new basket: the venue's price until the server prices it
            deliveryFee.value = restaurant.deliveryFee
            smallOrderFee.value = 0.0
        }

        val chosen = options ?: DishOptionsCatalog.defaultSelection(menuItem)
        // Same dish with the same options → one line
        val existing = items.indexOfFirst { it.menuItem.id == menuItem.id && it.options.toSet() == chosen.toSet() }
        if (existing >= 0) {
            val item = items[existing]
            items[existing] = item.copy(quantity = item.quantity + quantity)
        } else {
            items.add(
                CartItem(
                    menuItem = menuItem, quantity = quantity, restaurantId = restaurant.id,
                    restaurantName = restaurant.name, options = chosen
                )
            )
        }
    }

    /** How many of this dish are in the cart, all option variants together */
    fun countFor(menuItemId: String): Int = items.filter { it.menuItem.id == menuItemId }.sumOf { it.quantity }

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
        useBonuses.value = false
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

    /** Coordinates of the selected address (Almaty centre by default) */
    var latitude = mutableStateOf(43.2380)
    var longitude = mutableStateOf(76.9450)

    /** false until a point was picked on the map */
    var hasCoordinates = mutableStateOf(false)

    fun selectPicked(addr: String, lat: Double, lon: Double) {
        hasCoordinates.value = true
        latitude.value = lat
        longitude.value = lon
        selectAddress(tr("map_point_label"), addr)
    }

    fun selectAddress(lbl: String, addr: String) {
        if (addr != selectedAddress.value) hasCoordinates.value = false
        label.value = lbl
        selectedAddress.value = addr
        val parts = addr.split(",").map { it.trim() }.filter { it.isNotEmpty() }
        // "Алматы, проспект Достык, 148" → "проспект Достык, 148"
        shortDisplay.value = if (parts.size > 1) parts.drop(1).joinToString(", ") else addr
    }
}

/** Saved bank cards (masked data only) in SharedPreferences. Call [init] once from the Activity. */
object SavedCardsManager {
    private const val PREFS = "payment_cards"
    private const val KEY_CARDS = "saved_cards_v1"
    private const val KEY_SELECTED = "selected_card_v1"
    private var prefs: SharedPreferences? = null

    val cards = mutableStateListOf<SavedCard>()
    val selectedId = mutableStateOf<String?>(null)

    val selected: SavedCard?
        get() = cards.firstOrNull { it.id == selectedId.value } ?: cards.firstOrNull()

    fun init(context: Context) {
        if (prefs != null) return
        val p = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs = p
        cards.clear()
        runCatching {
            val arr = JSONArray(p.getString(KEY_CARDS, "[]"))
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                cards.add(
                    SavedCard(
                        id = o.getString("id"),
                        brand = runCatching { SavedCard.Brand.valueOf(o.getString("brand")) }.getOrDefault(SavedCard.Brand.OTHER),
                        last4 = o.getString("last4"),
                        expiry = o.getString("expiry"),
                        holder = o.optString("holder", "")
                    )
                )
            }
        }
        selectedId.value = p.getString(KEY_SELECTED, null)
    }

    fun add(card: SavedCard) {
        cards.add(card)
        selectedId.value = card.id
        save()
    }

    fun select(card: SavedCard) {
        selectedId.value = card.id
        save()
    }

    fun clearAll() {
        cards.clear()
        selectedId.value = null
        save()
    }

    fun remove(card: SavedCard) {
        cards.removeAll { it.id == card.id }
        if (selectedId.value == card.id) selectedId.value = cards.firstOrNull()?.id
        save()
    }

    private fun save() {
        val arr = JSONArray()
        cards.forEach {
            arr.put(
                JSONObject()
                    .put("id", it.id).put("brand", it.brand.name).put("last4", it.last4)
                    .put("expiry", it.expiry).put("holder", it.holder)
            )
        }
        prefs?.edit()?.putString(KEY_CARDS, arr.toString())?.putString(KEY_SELECTED, selectedId.value)?.apply()
    }
}

/** Delivery price label: "Бесплатно" for venues with free delivery */
fun deliveryFeeText(fee: Double): String =
    if (fee <= 0.0) LocalizationManager.tr("delivery_free") else kz.fangapp.delivery.data.model.formatTenge(fee)
