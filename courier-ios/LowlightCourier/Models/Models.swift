import SwiftUI

/// Mirrors backend `CourierOrderResponse`.
struct CourierOrder: Codable, Identifiable, Equatable {
    struct Venue: Codable, Equatable {
        var id: String?
        var name: String?
        var address: String?
        var phone: String?
        var latitude: Double?
        var longitude: Double?
    }

    struct Item: Codable, Equatable, Hashable {
        var name: String
        var quantity: Int
    }

    var id: String
    var status: String
    var venue: Venue?
    var customerName: String?
    var customerPhone: String?
    var deliveryAddress: String?
    var notes: String?
    var items: [Item]
    var totalAmount: Double
    var paymentMethod: String?
    var cashToCollect: Double
    var deliveryFee: Double
    var commission: Double
    var payout: Double
    var createdAt: Date?
    var assignedAt: Date?
    var pickedUpAt: Date?
    var deliveredAt: Date?

    var shortNumber: String { "#" + id.replacingOccurrences(of: "-", with: "").suffix(5).uppercased() }
    var itemsCount: Int { items.reduce(0) { $0 + $1.quantity } }
    var venueName: String { venue?.name ?? "Заведение" }

    var step: Step {
        switch status {
        case "delivering": return .toClient
        case "delivered": return .done
        case "cancelled": return .cancelled
        case "ready": return .readyAtVenue
        default: return .cooking
        }
    }

    enum Step {
        /// Venue is still cooking: drive there and wait.
        case cooking
        /// Order is ready: pick it up.
        case readyAtVenue
        case toClient
        case done
        case cancelled

        var title: String {
            switch self {
            case .cooking: return "Готовится в заведении"
            case .readyAtVenue: return "Готов — заберите"
            case .toClient: return "Везу клиенту"
            case .done: return "Доставлен"
            case .cancelled: return "Отменён заведением"
            }
        }

        var color: Color {
            switch self {
            case .cooking: return PColor.amber
            case .readyAtVenue: return PColor.green
            case .toClient: return PColor.blue
            case .done: return PColor.textSecondary
            case .cancelled: return PColor.red
            }
        }
    }
}

/// Mirrors backend `CourierMeResponse`.
struct CourierMe: Codable, Equatable {
    var id: String
    var fullName: String?
    var phone: String?
    var email: String?
    var onShift: Bool
    var commissionPercent: Int
    var todayDeliveries: Int
    var todayEarnings: Double
}

/// Mirrors backend `CourierEarningsResponse`.
struct Earnings: Codable, Equatable {
    var period: String
    var deliveries: Int
    var deliveryFees: Double
    var commission: Double
    var payout: Double
    var orders: [CourierOrder]
}

enum EarningsPeriod: String, CaseIterable, Identifiable {
    case today, week, month
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: return "Сегодня"
        case .week: return "7 дней"
        case .month: return "30 дней"
        }
    }
}
