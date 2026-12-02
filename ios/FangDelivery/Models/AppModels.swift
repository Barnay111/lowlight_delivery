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
struct Restaurant: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let rating: Double
    let reviewsCount: Int
    let deliveryTimeMin: Int
    let deliveryTimeMax: Int
    let priceCategory: String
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
        type == .delivery ? deliveryTimeDisplay : pickupTimeDisplay
    }
    
    var cuisineAndPriceDisplay: String {
        cuisineType
    }
    
    var formattedRating: String {
        String(format: "%.1f", rating)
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
        menuItem.price + options.reduce(0) { $0 + $1.price }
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
