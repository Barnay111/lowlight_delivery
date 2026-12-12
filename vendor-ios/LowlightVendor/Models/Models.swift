import SwiftUI

// MARK: - Orders

/// Mirrors backend `OrderResponse`. Statuses: pending, confirmed, preparing, ready, delivering, delivered, cancelled.
struct Order: Codable, Identifiable, Equatable {
    struct Item: Codable, Equatable, Hashable {
        var menuItemId: String?
        var name: String
        var price: Double
        var quantity: Int
    }

    var id: String
    var cafeId: String?
    var orderType: String
    var status: String
    var paymentMethod: String?
    var paymentStatus: String?
    var customerName: String?
    var customerPhone: String?
    var deliveryAddress: String?
    var notes: String?
    var itemsTotal: Double?
    var deliveryFee: Double?
    var totalAmount: Double
    var items: [Item]
    var createdAt: Date?
    /// Courier on the way; nil until a courier takes the order.
    var courierName: String?
    var courierPhone: String?
    /// Delivery carried by the venue's own courier (no platform courier).
    var deliveryByVenue: Bool?
    /// Table orders (QR menu): the table the waiter carries the order to.
    var tableId: String?
    var tableNumber: String?

    var status_: OrderStatus { OrderStatus(rawValue: status) ?? .pending }
    var isDelivery: Bool { orderType == "delivery" }
    var isDineIn: Bool { orderType == "dine_in" }
    var tableTitle: String? { isDineIn ? "Стол \(tableNumber ?? "?")" : nil }
    var shortNumber: String { "#" + id.replacingOccurrences(of: "-", with: "").suffix(5).uppercased() }
    var itemsCount: Int { items.reduce(0) { $0 + $1.quantity } }

    var paymentTitle: String {
        switch paymentMethod {
        case "cash": return "Наличными"
        case "kaspi": return "Kaspi перевод"
        case "kaspi_pay": return "Kaspi Pay · оплачено"
        case "halyk_epay": return "Картой онлайн · оплачено"
        case nil: return "—"
        case let other?: return other
        }
    }

    var typeTitle: String {
        switch orderType {
        case "delivery": return "Доставка"
        case "pickup": return "Самовывоз"
        case "dine_in", "dinein": return tableNumber.map { "В зале · стол \($0)" } ?? "В зале"
        default: return orderType
        }
    }
}

enum OrderStatus: String, CaseIterable {
    case pending, confirmed, preparing, ready, delivering, delivered, cancelled

    var title: String {
        switch self {
        case .pending: return "Новый"
        case .confirmed: return "Принят"
        case .preparing: return "Готовится"
        case .ready: return "Готов"
        case .delivering: return "В пути"
        case .delivered: return "Выдан"
        case .cancelled: return "Отменён"
        }
    }

    var color: Color {
        switch self {
        case .pending: return PColor.primary
        case .confirmed, .preparing: return PColor.amber
        case .ready: return PColor.green
        case .delivering: return PColor.blue
        case .delivered: return PColor.textSecondary
        case .cancelled: return PColor.red
        }
    }
}

/// The tabs on the orders board. Each order sits in exactly one.
enum OrderBoard: String, CaseIterable, Identifiable {
    case new, cooking, ready, history
    var id: String { rawValue }

    var title: String {
        switch self {
        case .new: return "Новые"
        case .cooking: return "Готовятся"
        case .ready: return "Готовы"
        case .history: return "История"
        }
    }

    func contains(_ status: OrderStatus) -> Bool {
        switch self {
        case .new: return status == .pending
        case .cooking: return status == .confirmed || status == .preparing
        case .ready: return status == .ready || status == .delivering
        case .history: return [.delivered, .cancelled].contains(status)
        }
    }
}

// MARK: - Tables (QR menu)

/// Mirrors backend `StaffTableResponse`. `qrUrl` is what the printed QR code opens.
struct DiningTable: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var tableNumber: String
    var capacity: Int
    var qrToken: String
    var qrUrl: String

    var title: String { "Стол \(tableNumber)" }
}

struct TableUpsert: Codable {
    var tableNumber: String
    var capacity: Int?
}

// MARK: - Menu

/// Mirrors backend `MenuItemResponse`.
struct MenuItem: Codable, Identifiable, Equatable {
    var id: String
    var categoryId: String?
    var nameKk: String?
    var nameRu: String?
    var nameEn: String?
    var descriptionKk: String?
    var descriptionRu: String?
    var descriptionEn: String?
    var imageUrl: String?
    var imageKey: String?
    var price: Double
    var originalPrice: Double?
    var available: Bool
    var popular: Bool
    var stopList: Bool

    var title: String { nameRu ?? nameEn ?? nameKk ?? "Без названия" }
    var isOrderable: Bool { available && !stopList }
}

/// Mirrors backend `CategoryResponse`.
struct MenuCategory: Codable, Identifiable, Equatable {
    var id: String
    var nameKk: String?
    var nameRu: String?
    var nameEn: String?
    var iconUrl: String?
    var sortOrder: Int?

    var title: String { nameRu ?? nameEn ?? nameKk ?? "Без названия" }
}

/// Body of PUT/POST `/staff/menu-items`. PUT replaces every field, so always send the whole item.
struct MenuItemUpsert: Codable {
    var categoryId: String?
    var nameKk: String?
    var nameRu: String?
    var nameEn: String?
    var descriptionKk: String?
    var descriptionRu: String?
    var descriptionEn: String?
    var imageUrl: String?
    var imageKey: String?
    var price: Double
    var originalPrice: Double?
    var available: Bool?
    var popular: Bool?
    var stopList: Bool?

    init(_ item: MenuItem) {
        categoryId = item.categoryId
        nameKk = item.nameKk; nameRu = item.nameRu; nameEn = item.nameEn
        descriptionKk = item.descriptionKk; descriptionRu = item.descriptionRu; descriptionEn = item.descriptionEn
        imageUrl = item.imageUrl; imageKey = item.imageKey
        price = item.price; originalPrice = item.originalPrice
        available = item.available; popular = item.popular; stopList = item.stopList
    }
}

struct CategoryUpsert: Codable {
    var nameKk: String?
    var nameRu: String?
    var nameEn: String?
    var iconUrl: String?
    var sortOrder: Int?
}

// MARK: - Venue

/// The subset of backend `RestaurantResponse` the vendor app shows.
struct Venue: Codable, Equatable {
    var id: String
    var nameRu: String?
    var nameEn: String?
    var nameKk: String?
    var address: String?
    var phone: String?
    var city: String?
    var imageUrl: String?
    var open: Bool
    var deliveryTimeMin: Int?
    var deliveryTimeMax: Int?
    var minimumOrder: Double?
    /// The venue delivers with its own couriers; without them it is pickup-only.
    var ownCouriers: Bool?
    var deliveryEnabled: Bool?

    var title: String { nameRu ?? nameEn ?? nameKk ?? "Заведение" }
}

/// Mirrors backend `AnalyticsResponse`.
struct TodayStats: Codable, Equatable {
    var orderCount: Int
    var revenue: Double
    var averageCheck: Double
}
