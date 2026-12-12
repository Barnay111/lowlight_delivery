import Foundation
import Combine

// MARK: - Backend DTO Decodables
struct BackendRestaurantResponse: Codable {
    let id: String
    let nameEn: String?
    let nameRu: String?
    let descriptionEn: String?
    let descriptionRu: String?
    let imageUrl: String?
    let bannerUrl: String?
    let address: String?
    let city: String?
    let rating: Double?
    let deliveryTimeMin: Int?
    let deliveryTimeMax: Int?
    let deliveryFee: Double?
    let minimumOrder: Double?
    let cuisineTags: [String]?
    let open: Bool?
}

struct BackendMenuItemResponse: Codable {
    let id: String
    let cafeId: String?
    let categoryId: String?
    let nameEn: String?
    let nameRu: String?
    let descriptionEn: String?
    let descriptionRu: String?
    let imageUrl: String?
    let price: Double?
    let originalPrice: Double?
    let ratingPercentage: Int?
    let reviewsCount: Int?
    let popular: Bool?
    let preparationTime: Int?
}

struct BackendCategoryResponse: Codable {
    let id: String
    let nameEn: String?
    let nameRu: String?
    let iconUrl: String?
}

struct BackendRestaurantDetailResponse: Codable {
    let restaurant: BackendRestaurantResponse
    let categories: [BackendCategoryResponse]?
    let menuItems: [BackendMenuItemResponse]?
}

struct BackendCreateOrderRequest: Codable {
    let cafeId: String
    let orderType: String
    let paymentMethod: String
    let customerName: String
    let customerPhone: String
    let deliveryAddress: String?
    let notes: String?
    let items: [BackendOrderItemRequest]
    /// Venue bonuses to spend; nil = none (server checks balance and the venue's limit)
    var bonusToSpend: Double? = nil
    /// Delivery point: the server prices delivery by distance from the venue
    var deliveryLatitude: Double? = nil
    var deliveryLongitude: Double? = nil
    
    struct BackendOrderItemRequest: Codable {
        let menuItemId: String
        let quantity: Int
        /// Personalization, e.g. ["size:double", "extra:cheese"]
        var options: [String] = []
    }
}

struct BackendOrderResponse: Codable {
    let id: String
    let status: String
    let totalPrice: Double?
    let deliveryFee: Double?
    let smallOrderFee: Double?
    let createdAt: String?
    let bonusSpent: Double?
    let bonusEarned: Double?
}

// MARK: - API Client Service
final class APIClient: ObservableObject {
    static let shared = APIClient()
    
    @Published var isConnectedToLiveBackend: Bool = false
    @Published var lastError: String? = nil
    
    private var baseURLString: String = "http://localhost:8081/api/v1"
    private let session: URLSession
    
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 8.0
        self.session = URLSession(configuration: config)
    }
    
    var baseURL: String { baseURLString }

    func setBaseURL(_ url: String) {
        self.baseURLString = url
    }
    
    // MARK: - Submit Order
    func placeOrder(
        restaurantId: String,
        restaurantName: String,
        items: [CartItem],
        subtotal: Double,
        deliveryFee: Double,
        discount: Double,
        total: Double,
        orderType: OrderType = .delivery,
        deliveryAddress: String,
        estimatedTime: String = "35 - 40 min",
        paymentMethod: PaymentMethod,
        bonusToSpend: Double = 0,
        bonusToEarn: Double = 0
    ) async throws -> PlacedOrder {
        // The catalog id is the venue's app key ("rest_bk"); the order API needs its UUID.
        let cafeId = await MainActor.run {
            CatalogStore.shared.restaurants.first { $0.id == restaurantId }?.backendId ?? restaurantId
        }
        let point = orderType == .delivery ? DeliveryPricingService.shared.knownCoordinate(for: deliveryAddress) : nil
        let orderReq = BackendCreateOrderRequest(
            cafeId: cafeId,
            orderType: orderType.rawValue,
            paymentMethod: paymentMethod.rawValue,
            customerName: UserProfileManager.shared.profile.name.isEmpty ? "Guest" : UserProfileManager.shared.profile.name,
            customerPhone: UserProfileManager.shared.profile.phone,
            deliveryAddress: deliveryAddress,
            notes: "",
            items: items.map { BackendCreateOrderRequest.BackendOrderItemRequest(menuItemId: $0.menuItem.id, quantity: $0.quantity, options: $0.options.flatMap { o in Array(repeating: "\(o.groupId):\(o.optionId)", count: o.quantity) }) },
            bonusToSpend: bonusToSpend > 0 ? bonusToSpend : nil,
            deliveryLatitude: point?.latitude,
            deliveryLongitude: point?.longitude
        )
        
        let orderId = "#\(Int.random(in: 100000...999999))"
        let fallbackOrder = PlacedOrder(
            id: orderId,
            restaurantName: restaurantName,
            itemsCount: items.reduce(0) { $0 + $1.quantity },
            subtotal: subtotal,
            deliveryFee: deliveryFee,
            discount: discount,
            total: total,
            address: deliveryAddress,
            paymentMethod: paymentMethod.title,
            orderType: orderType.rawValue,
            status: "Order Confirmed",
            createdAt: Date(),
            estimatedDeliveryTime: estimatedTime,
            bonusSpent: bonusToSpend,
            bonusToEarn: bonusToEarn,
            isOnServer: false
        )
        
        guard let url = URL(string: "\(baseURLString)/orders") else {
            return fallbackOrder
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Bonuses are per client: the server needs to know who is ordering
        if let token = Keychain.get("access_token") {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        do {
            request.httpBody = try JSONEncoder().encode(orderReq)
            let (data, response) = try await session.data(for: request)
            if let httpResponse = response as? HTTPURLResponse, (200...201).contains(httpResponse.statusCode) {
                if let decoded = try? JSONDecoder().decode(BackendOrderResponse.self, from: data) {
                    return PlacedOrder(
                        id: decoded.id,
                        restaurantName: restaurantName,
                        itemsCount: items.reduce(0) { $0 + $1.quantity },
                        subtotal: subtotal,
                        deliveryFee: (decoded.deliveryFee ?? deliveryFee) + (decoded.smallOrderFee ?? 0),
                        discount: discount,
                        total: decoded.totalPrice ?? total,
                        address: deliveryAddress,
                        paymentMethod: paymentMethod.title,
                        orderType: orderType.rawValue,
                        status: decoded.status,
                        createdAt: Date(),
                        estimatedDeliveryTime: estimatedTime,
                        bonusSpent: decoded.bonusSpent ?? 0,
                        bonusToEarn: bonusToEarn,
                        isOnServer: true
                    )
                }
            }
        } catch {
            // Live backend unavailable, return local confirmed order
        }
        return fallbackOrder
    }
}
