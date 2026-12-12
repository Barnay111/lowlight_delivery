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
    val preparationTime: Int? = null,
    /** Venue's own menu section ("Комбо", "Донеры"…); null = grouped by the shared food categories */
    val sectionRu: String? = null,
    val sectionKk: String? = null,
    val sectionEn: String? = null,
    /** Portion size as printed on the venue's menu ("547 г", "500 мл") */
    val weight: String? = null,
    /** App-side personalization options apply (off for venues with their own real menu) */
    val optionsEnabled: Boolean = false
) {
    val section: String?
        get() = when (LocalizationManager.currentLanguage.value) {
            AppLanguage.KK -> sectionKk ?: sectionRu
            AppLanguage.RU -> sectionRu
            AppLanguage.EN -> sectionEn ?: sectionRu
        }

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

/** One day of a venue's schedule; dayOfWeek 0 = Sunday … 6 = Saturday, times "HH:mm" */
data class WorkingDay(val dayOfWeek: Int, val open: String?, val close: String?, val dayOff: Boolean)

/**
 * The venue's own bonus program (it funds it; the platform only runs it). Bonuses earned at a
 * venue are spent only at that venue. Rules come from the catalog.
 */
data class VenueLoyalty(
    /** Share of the food total credited after delivery, e.g. 5.0 = 5% */
    val accrualPercent: Double,
    /** Max share of the food total payable with bonuses */
    val maxRedeemPercent: Double,
    /** Balance burns after this many days without an order at the venue */
    val inactivityExpiryDays: Int
) {
    /** Whole tenge, rounded down, same as the server */
    fun bonusToEarn(itemsTotal: Double, bonusSpent: Double = 0.0): Double =
        kotlin.math.floor((itemsTotal - bonusSpent).coerceAtLeast(0.0) * accrualPercent / 100)

    fun maxRedeemable(itemsTotal: Double, balance: Double): Double =
        minOf(balance, kotlin.math.floor(itemsTotal * maxRedeemPercent / 100))
}

/** GET /api/v1/loyalty/balances — one row per venue where the client has bonuses */
data class LoyaltyBalance(
    val restaurantId: String,
    /** Matches Restaurant.id (catalog app key) */
    val venueKey: String?,
    val restaurantName: String?,
    val balance: Double,
    /** ISO-8601; null when the venue has no rules */
    val expiresAt: String?,
    /** false = venue paused its program; the balance can still be spent */
    val accruing: Boolean,
    val accrualPercent: Double?,
    val maxRedeemPercent: Double?
)

data class Restaurant(
    val id: String,
    /** Database id on the backend (orders) */
    val backendId: String? = null,
    val name: String,
    val rating: Double,
    val reviewsCount: Int,
    val deliveryTimeMin: Int,
    val deliveryTimeMax: Int,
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
    val menuItems: List<FoodMenuItem> = emptyList(),
    /** Venue phone and weekly hours as entered on the backend; empty when not filled in */
    val phone: String? = null,
    val workingHours: List<WorkingDay> = emptyList(),
    /** Venue bonus program; null when the venue has none */
    val loyalty: VenueLoyalty? = null,
    /** false: the venue has no couriers of its own, so pickup only */
    val deliveryEnabled: Boolean = true,
    /** Delivery is carried by the venue's own courier, not by Lowlight */
    val deliveryByVenue: Boolean = false
) {
    /** "Ежедневно 09:00 – 22:00", or one line per day (Mon…Sun); null when hours are not filled in */
    val workingHoursDisplay: String?
        get() {
            if (workingHours.isEmpty()) return null
            val lang = LocalizationManager.currentLanguage.value
            fun range(d: WorkingDay): String =
                if (d.dayOff || d.open == null || d.close == null)
                    when (lang) { AppLanguage.EN -> "closed"; AppLanguage.KK -> "демалыс"; else -> "выходной" }
                else "${d.open} – ${d.close}"
            val byDay = workingHours.associateBy { it.dayOfWeek }
            if (byDay.size == 7 && workingHours.map(::range).toSet().size == 1) {
                val daily = when (lang) { AppLanguage.EN -> "Daily"; AppLanguage.KK -> "Күн сайын"; else -> "Ежедневно" }
                return "$daily ${range(workingHours.first())}"
            }
            val names = when (lang) {
                AppLanguage.EN -> listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
                AppLanguage.KK -> listOf("Жс", "Дс", "Сс", "Ср", "Бс", "Жм", "Сн")
                else -> listOf("Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб")
            }
            return listOf(1, 2, 3, 4, 5, 6, 0).mapNotNull { i -> byDay[i]?.let { "${names[i]}  ${range(it)}" } }
                .joinToString("\n")
        }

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
        get() = cuisineType

    val formattedRating: String
        get() = if (reviewsCount == 0) kz.fangapp.delivery.data.state.LocalizationManager.tr("new_badge") else String.format("%.1f", rating)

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
    val estimatedDeliveryTime: String,
    /** Venue bonuses spent on this order (already subtracted from total) */
    val bonusSpent: Double = 0.0,
    /** Venue bonuses credited once the order is delivered */
    val bonusToEarn: Double = 0.0
)
