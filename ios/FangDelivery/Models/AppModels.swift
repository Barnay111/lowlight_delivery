import Foundation

// MARK: - Category Model
struct FoodCategory: Identifiable, Hashable, Codable {
    let id: String
    let nameRu: String
    let nameKk: String
    let nameEn: String
    let imageName: String
    let iconUrl: String?
    
    init(
        id: String,
        nameRu: String,
        nameKk: String,
        nameEn: String,
        imageName: String = "cat_burger",
        iconUrl: String? = nil
    ) {
        self.id = id
        self.nameRu = nameRu
        self.nameKk = nameKk
        self.nameEn = nameEn
        self.imageName = imageName
        self.iconUrl = iconUrl
    }
    
    var name: String {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return nameKk
        case .ru: return nameRu
        case .en: return nameEn
        }
    }
}

// MARK: - Currency Formatter for Tenge (₸)
func formatTenge(_ amount: Double) -> String {
    let intVal = Int(amount.rounded())
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = " "
    let formatted = formatter.string(from: NSNumber(value: intVal)) ?? "\(intVal)"
    return "\(formatted) ₸"
}

// MARK: - MenuItem Model
struct FoodMenuItem: Identifiable, Hashable, Codable {
    let id: String
    let restaurantId: String
    let categoryId: String
    let nameRu: String
    let nameKk: String
    let nameEn: String
    let descriptionRu: String
    let descriptionKk: String
    let descriptionEn: String
    let price: Double
    let originalPrice: Double?
    let rating: Double
    let reviewsCount: Int
    let imageUrl: String
    let isPopular: Bool
    let preparationTime: Int?
    /// Venue's own menu section ("Комбо", "Донеры"…); nil = grouped by the shared food categories
    var sectionRu: String? = nil
    var sectionKk: String? = nil
    var sectionEn: String? = nil
    /// Portion size as printed on the venue's menu ("547 г", "500 мл")
    var weight: String? = nil
    /// App-side personalization options apply (off for venues with their own real menu)
    var optionsEnabled: Bool = false

    var section: String? {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return sectionKk ?? sectionRu
        case .ru: return sectionRu
        case .en: return sectionEn ?? sectionRu
        }
    }

    /// Dish has no reviews yet
    var isNew: Bool { reviewsCount == 0 }
    
    var name: String {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return nameKk
        case .ru: return nameRu
        case .en: return nameEn
        }
    }
    
    var description: String {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return descriptionKk
        case .ru: return descriptionRu
        case .en: return descriptionEn
        }
    }
    
    var formattedPrice: String {
        formatTenge(price)
    }
    
    var formattedOriginalPrice: String? {
        guard let originalPrice else { return nil }
        return formatTenge(originalPrice)
    }
}

// MARK: - Restaurant Model
/// One day of a venue's schedule; dayOfWeek 0 = Sunday … 6 = Saturday, times "HH:mm"
struct WorkingDay: Hashable, Codable {
    let dayOfWeek: Int
    let open: String?
    let close: String?
    let dayOff: Bool
}

// MARK: - Venue bonus program
/// The venue's own bonus program (it funds it; the platform only runs it). Bonuses earned at a
/// venue are spent only at that venue. Rules come from the catalog; nil = venue has no program.
struct VenueLoyalty: Hashable, Codable {
    /// Share of the food total credited after delivery, e.g. 5 = 5%
    let accrualPercent: Double
    /// Max share of the food total payable with bonuses
    let maxRedeemPercent: Double
    /// Balance burns after this many days without an order at the venue
    let inactivityExpiryDays: Int

    /// Whole tenge, rounded down, same as the server
    func bonusToEarn(itemsTotal: Double, bonusSpent: Double = 0) -> Double {
        (max(0, itemsTotal - bonusSpent) * accrualPercent / 100).rounded(.down)
    }

    func maxRedeemable(itemsTotal: Double, balance: Double) -> Double {
        min(balance, (itemsTotal * maxRedeemPercent / 100).rounded(.down))
    }
}

/// GET /api/v1/loyalty/balances — one row per venue where the client has bonuses
struct LoyaltyBalance: Identifiable, Hashable, Codable {
    var id: String { restaurantId }
    let restaurantId: String
    /// Matches Restaurant.id (catalog app key)
    let venueKey: String?
    let restaurantName: String?
    let balance: Double
    /// ISO-8601; nil when the venue has no rules
    let expiresAt: String?
    /// false = venue paused its program; the balance can still be spent
    let accruing: Bool
    let accrualPercent: Double?
    let maxRedeemPercent: Double?
}

struct Restaurant: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let rating: Double
    let reviewsCount: Int
    let deliveryTimeMin: Int
    let deliveryTimeMax: Int
    let cuisineTypeRu: String
    let cuisineTypeKk: String
    let cuisineTypeEn: String
    let imageUrl: String
    let bannerUrl: String
    let address: String
    let city: String
    let deliveryFee: Double
    let freeDeliveryThreshold: Double
    let isOpen: Bool
    let tags: [String]
    let menuItems: [FoodMenuItem]
    /// Database id on the backend (orders)
    var backendId: String? = nil
    /// Venue phone and weekly hours as entered on the backend; nil/empty when not filled in
    var phone: String? = nil
    var workingHours: [WorkingDay]? = nil
    /// Venue bonus program; nil when the venue has none
    var loyalty: VenueLoyalty? = nil
    /// false: the venue has no couriers of its own, so pickup only. nil (older data) = delivers
    var deliveryEnabled: Bool? = nil
    /// Delivery is carried by the venue's own courier, not by Lowlight
    var deliveryByVenue: Bool? = nil

    var canDeliver: Bool { deliveryEnabled ?? true }

    /// "Ежедневно 09:00 – 22:00", or one line per day (Mon…Sun); nil when hours are not filled in
    var workingHoursDisplay: String? {
        guard let days = workingHours, !days.isEmpty else { return nil }
        let lang = LocalizationManager.shared.currentLanguage
        func range(_ d: WorkingDay) -> String {
            if d.dayOff || d.open == nil || d.close == nil {
                return lang == .en ? "closed" : (lang == .kk ? "демалыс" : "выходной")
            }
            return "\(d.open!) – \(d.close!)"
        }
        let byDay = Dictionary(days.map { ($0.dayOfWeek, $0) }, uniquingKeysWith: { a, _ in a })
        if byDay.count == 7, Set(days.map(range)).count == 1, let first = days.first {
            let daily = lang == .en ? "Daily" : (lang == .kk ? "Күн сайын" : "Ежедневно")
            return "\(daily) \(range(first))"
        }
        let names: [String] = lang == .en ? ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
            : lang == .kk ? ["Жс", "Дс", "Сс", "Ср", "Бс", "Жм", "Сн"]
            : ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]
        return [1, 2, 3, 4, 5, 6, 0].compactMap { i in byDay[i].map { "\(names[i])  \(range($0))" } }
            .joined(separator: "\n")
    }
    
    var cuisineType: String {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return cuisineTypeKk
        case .ru: return cuisineTypeRu
        case .en: return cuisineTypeEn
        }
    }
    
    var deliveryTimeDisplay: String {
        switch LocalizationManager.shared.currentLanguage {
        case .kk: return "\(deliveryTimeMin) - \(deliveryTimeMax) мин"
        case .ru: return "\(deliveryTimeMin) - \(deliveryTimeMax) мин"
        case .en: return "\(deliveryTimeMin) - \(deliveryTimeMax) min"
        }
    }
    
    /// Time until the order is ready to be picked up at the restaurant
    var pickupTimeDisplay: String {
        let low = max(10, deliveryTimeMin - 20)
        let high = low + 5
        switch LocalizationManager.shared.currentLanguage {
        case .kk, .ru: return "\(low) - \(high) мин"
        case .en: return "\(low) - \(high) min"
        }
    }
    
    func timeDisplay(for type: OrderType) -> String {
        if type == .delivery && !canDeliver { return tr("pickup_only") }
        return type == .delivery ? deliveryTimeDisplay : pickupTimeDisplay
    }
    
    /// Biggest dish discount on the menu, e.g. 22 for −22%; nil when nothing is discounted
    var maxDiscountPercent: Int? {
        let best = menuItems.compactMap { item -> Double? in
            guard let original = item.originalPrice, original > item.price else { return nil }
            return (1 - item.price / original) * 100
        }.max()
        return best.map { Int($0.rounded()) }
    }

    var cuisineAndPriceDisplay: String {
        cuisineType
    }
    
    var formattedRating: String {
        reviewsCount == 0 ? tr("new_badge") : String(format: "%.1f", rating)
    }
    
    var formattedReviewsCount: String {
        if reviewsCount >= 1000 {
            return String(format: "%.1fk", Double(reviewsCount) / 1000.0)
        }
        return "\(reviewsCount)"
    }
}

// MARK: - Cart Item Model
struct CartItem: Identifiable, Hashable {
    let id: UUID
    let menuItem: FoodMenuItem
    var quantity: Int
    let restaurantId: String
    let restaurantName: String
    /// Personalization chosen in the dish sheet
    let options: [SelectedDishOption]
    
    init(menuItem: FoodMenuItem, quantity: Int = 1, restaurantId: String, restaurantName: String, options: [SelectedDishOption] = []) {
        self.id = UUID()
        self.menuItem = menuItem
        self.quantity = quantity
        self.restaurantId = restaurantId
        self.restaurantName = restaurantName
        self.options = options
    }
    
    /// Dish price + option surcharges
    var unitPrice: Double {
        menuItem.price + options.reduce(0) { $0 + $1.totalPrice }
    }
    
    var totalItemPrice: Double {
        unitPrice * Double(quantity)
    }
    
    /// "Двойной, + Сыр, без лука"
    var optionsSummary: String {
        options.map(\.displayName).joined(separator: ", ")
    }
}

// MARK: - Payment Method Enum
/// Only online card payment is supported.
enum PaymentMethod: String, CaseIterable, Identifiable, Codable {
    case payOnline = "online"
    
    var id: String { rawValue }
    var title: String { tr("pay_online") }
    var iconName: String { "creditcard" }
}

// MARK: - Saved bank card (masked — full number and CVV are never stored)
struct SavedCard: Identifiable, Codable, Hashable {
    enum Brand: String, Codable {
        case visa, mastercard, mir, unionpay, amex, other

        var title: String {
            switch self {
            case .visa: return "Visa"
            case .mastercard: return "Mastercard"
            case .mir: return "МИР"
            case .unionpay: return "UnionPay"
            case .amex: return "Amex"
            case .other: return tr("card_generic")
            }
        }

        static func detect(_ digits: String) -> Brand {
            if digits.hasPrefix("4") { return .visa }
            if let p2 = Int(digits.prefix(2)), (51...55).contains(p2) { return .mastercard }
            if let p4 = Int(digits.prefix(4)), (2221...2720).contains(p4) { return .mastercard }
            if let p4 = Int(digits.prefix(4)), (2200...2204).contains(p4) { return .mir }
            if digits.hasPrefix("62") { return .unionpay }
            if digits.hasPrefix("34") || digits.hasPrefix("37") { return .amex }
            return .other
        }
    }

    var id: String = UUID().uuidString
    let brand: Brand
    let last4: String
    let expiry: String      // "MM/YY"
    let holder: String

    var maskedTitle: String { "\(brand.title) •••• \(last4)" }
}

// MARK: - Placed Order Model
struct PlacedOrder: Identifiable, Codable {
    let id: String
    let restaurantName: String
    let itemsCount: Int
    let subtotal: Double
    let deliveryFee: Double
    let discount: Double
    let total: Double
    let address: String
    let paymentMethod: String
    let orderType: String
    let status: String
    let createdAt: Date
    let estimatedDeliveryTime: String
    /// Venue bonuses spent on this order (already subtracted from total)
    var bonusSpent: Double? = nil
    /// Venue bonuses that will be credited once the order is delivered
    var bonusToEarn: Double? = nil
    /// true = the backend accepted the order (its bonuses live on the server, not in the local ledger)
    var isOnServer: Bool? = nil
}

// MARK: - Order Type (Delivery / Pickup)
enum OrderType: String, CaseIterable, Identifiable, Codable {
    case delivery
    case pickup
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .delivery: return tr("order_type_delivery")
        case .pickup: return tr("order_type_pickup")
        }
    }
    
    var iconName: String {
        switch self {
        case .delivery: return "bicycle"
        case .pickup: return "bag"
        }
    }
}
