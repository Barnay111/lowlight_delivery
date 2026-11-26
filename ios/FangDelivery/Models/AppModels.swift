import Foundation

// MARK: - Category Model
struct FoodCategory: Identifiable, Hashable, Codable {
    let id: String
    let nameRu: String
    let nameKk: String
    let nameEn: String
    let imageName: String
    let iconEmoji: String
    let iconUrl: String?
    
    init(
        id: String,
        nameRu: String,
        nameKk: String,
        nameEn: String,
        imageName: String = "cat_burger",
        iconEmoji: String = "🍔",
        iconUrl: String? = nil
    ) {
        self.id = id
        self.nameRu = nameRu
        self.nameKk = nameKk
        self.nameEn = nameEn
        self.imageName = imageName
        self.iconEmoji = iconEmoji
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
    
    var cuisineAndPriceDisplay: String {
        "\(priceCategory) \(cuisineType)"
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
    
    init(menuItem: FoodMenuItem, quantity: Int = 1, restaurantId: String, restaurantName: String) {
        self.id = UUID()
        self.menuItem = menuItem
        self.quantity = quantity
        self.restaurantId = restaurantId
        self.restaurantName = restaurantName
    }
    
    var totalItemPrice: Double {
        menuItem.price * Double(quantity)
    }
}

// MARK: - Payment Method Enum
enum PaymentMethod: String, CaseIterable, Identifiable, Codable {
    case cashOnDelivery = "cash"
    case payOnline = "online"
    case kaspiPay = "kaspi"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .cashOnDelivery: return tr("cash_on_delivery")
        case .payOnline: return tr("pay_online")
        case .kaspiPay: return "Kaspi Pay"
        }
    }
    
    var iconName: String {
        switch self {
        case .cashOnDelivery: return "banknote"
        case .payOnline: return "creditcard"
        case .kaspiPay: return "qrcode"
        }
    }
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
