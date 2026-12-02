package kz.fangapp.delivery.data.model

import kz.fangapp.delivery.data.state.AppLanguage
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.tr
import java.util.UUID

data class FoodCategory(
    val id: String,
    val nameRu: String,
    val nameKk: String,
    val nameEn: String,
    val imageResName: String,
    val iconEmoji: String = "🍔"
) {
    val name: String
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.KK -> nameKk
            AppLanguage.RU -> nameRu
            AppLanguage.EN -> nameEn
        }
}

data class FoodMenuItem(
    val id: String,
    val restaurantId: String,
    val categoryId: String,
    val nameRu: String,
    val nameKk: String,
    val nameEn: String,
    val descriptionRu: String,
    val descriptionKk: String,
    val descriptionEn: String,
    val price: Double,
    val originalPrice: Double? = null,
    val rating: Double,
    val reviewsCount: Int,
    val imageResName: String,
    val isPopular: Boolean = false,
    val preparationTime: Int? = null
) {
    val name: String
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.KK -> nameKk
            AppLanguage.RU -> nameRu
            AppLanguage.EN -> nameEn
        }

    val description: String
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.KK -> descriptionKk
            AppLanguage.RU -> descriptionRu
            AppLanguage.EN -> descriptionEn
        }

    val formattedPrice: String
        get() = formatTenge(price)

    val formattedOriginalPrice: String?
        get() = originalPrice?.let { formatTenge(it) }
}

fun formatTenge(amount: Double): String {
    val intVal = amount.toLong()
    val formatted = String.format("%,d", intVal).replace(',', ' ')
    return "$formatted ₸"
}

data class Restaurant(
    val id: String,
    val name: String,
    val rating: Double,
    val reviewsCount: Int,
    val deliveryTimeMin: Int,
    val deliveryTimeMax: Int,
    val priceCategory: String,
    val cuisineTypeRu: String,
    val cuisineTypeKk: String,
    val cuisineTypeEn: String,
    val imageResName: String,
    val bannerResName: String,
    val address: String,
    val city: String,
    val deliveryFee: Double = 2.0,
    val freeDeliveryThreshold: Double = 15.0,
    val isOpen: Boolean = true,
    val tags: List<String> = emptyList(),
    val menuItems: List<FoodMenuItem> = emptyList()
) {
    val cuisineType: String
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.KK -> cuisineTypeKk
            AppLanguage.RU -> cuisineTypeRu
            AppLanguage.EN -> cuisineTypeEn
        }

    val deliveryTimeDisplay: String
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.EN -> "$deliveryTimeMin - $deliveryTimeMax min"
            else -> "$deliveryTimeMin - $deliveryTimeMax мин"
        }

    val cuisineAndPriceDisplay: String
        get() = "$priceCategory $cuisineType"

    val formattedRating: String
        get() = String.format("%.1f", rating)

    val formattedReviewsCount: String
        get() = if (reviewsCount >= 1000) String.format("%.1fk", reviewsCount / 1000.0) else "$reviewsCount"
}

data class CartItem(
    val id: String = UUID.randomUUID().toString(),
    val menuItem: FoodMenuItem,
    var quantity: Int = 1,
    val restaurantId: String,
    val restaurantName: String,
    val options: List<SelectedDishOption> = emptyList()
) {
    /** Dish price plus option surcharges */
    val unitPrice: Double get() = menuItem.price + options.sumOf { it.price }
    val totalItemPrice: Double get() = unitPrice * quantity
    val optionsSummary: String get() = options.joinToString(", ") { it.displayName }
}

enum class PaymentMethod(val id: String) {
    PAY_ONLINE("online");

    val title: String
        get() = tr("pay_online")
}

/** Saved bank card. Only masked data is stored: never the full number or CVV. */
data class SavedCard(
    val id: String = UUID.randomUUID().toString(),
    val brand: Brand,
    val last4: String,
    val expiry: String,
    val holder: String = ""
) {
    enum class Brand(val title: String) {
        VISA("Visa"), MASTERCARD("Mastercard"), MIR("МИР"), UNIONPAY("UnionPay"), AMEX("Amex"), OTHER("Card");

        companion object {
            fun detect(digits: String): Brand = when {
                digits.startsWith("4") -> VISA
                digits.take(2).toIntOrNull() in 51..55 || digits.take(4).toIntOrNull() in 2221..2720 -> MASTERCARD
                digits.take(4).toIntOrNull() in 2200..2204 -> MIR
                digits.startsWith("62") -> UNIONPAY
                digits.startsWith("34") || digits.startsWith("37") -> AMEX
                else -> OTHER
            }
        }
    }

    val maskedTitle: String get() = "${brand.title} •••• $last4"
}

data class PlacedOrder(
    val id: String,
    val restaurantName: String,
    val itemsCount: Int,
    val subtotal: Double,
    val deliveryFee: Double,
    val discount: Double,
    val total: Double,
    val address: String,
    val paymentMethod: String,
    val orderType: String,
    val status: String,
    val estimatedDeliveryTime: String
)
