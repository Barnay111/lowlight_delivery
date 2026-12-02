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
    let createdAt: String?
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
    
    // MARK: - Fetch Restaurants
    func fetchRestaurants(query: String? = nil, tag: String? = nil) async -> [Restaurant] {
        var components = URLComponents(string: "\(baseURLString)/restaurants")
        var queryItems: [URLQueryItem] = []
        if let query, !query.isEmpty { queryItems.append(URLQueryItem(name: "query", value: query)) }
        if let tag, tag != "All" { queryItems.append(URLQueryItem(name: "tag", value: tag)) }
        if !queryItems.isEmpty { components?.queryItems = queryItems }
        
        guard let url = components?.url else { return MockData.restaurants }
        
        do {
            let (data, response) = try await session.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return MockData.restaurants
            }
            let backendList = try JSONDecoder().decode([BackendRestaurantResponse].self, from: data)
            DispatchQueue.main.async { self.isConnectedToLiveBackend = true }
            return backendList.map { item in
                let tag = item.cuisineTags?.joined(separator: ", ") ?? "Fast Food"
                return Restaurant(
                    id: item.id,
                    name: item.nameEn ?? item.nameRu ?? "Restaurant",
                    rating: item.rating ?? 4.6,
                    reviewsCount: 1500,
                    deliveryTimeMin: item.deliveryTimeMin ?? 35,
                    deliveryTimeMax: item.deliveryTimeMax ?? 40,
                    priceCategory: "$$",
                    cuisineTypeRu: item.cuisineTags?.joined(separator: ", ") ?? "Фастфуд",
                    cuisineTypeKk: item.cuisineTags?.joined(separator: ", ") ?? "Фастфуд",
                    cuisineTypeEn: tag,
                    imageUrl: item.imageUrl ?? "logo_bk",
                    bannerUrl: item.bannerUrl ?? "logo_bk",
                    address: item.address ?? "Main Boulevard, Faisalabad",
                    city: item.city ?? "Faisalabad",
                    deliveryFee: item.deliveryFee ?? 2.0,
                    freeDeliveryThreshold: 15.0,
                    isOpen: item.open ?? true,
                    tags: ["All", "Top Rated", "Popular", "Fast Delivery"],
                    menuItems: MockData.burgerKingMenu
                )
            }
        } catch {
            DispatchQueue.main.async { self.isConnectedToLiveBackend = false }
            return MockData.restaurants
        }
    }
    
    // MARK: - Fetch Categories
    func fetchCategories() async -> [FoodCategory] {
        guard let url = URL(string: "\(baseURLString)/categories") else {
            return MockData.categories
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return MockData.categories
            }
            let backendCategories = try JSONDecoder().decode([BackendCategoryResponse].self, from: data)
            DispatchQueue.main.async { self.isConnectedToLiveBackend = true }
            if backendCategories.isEmpty { return MockData.categories }
            return backendCategories.enumerated().map { index, cat in
                let img = ["cat_pizza", "cat_burger", "cat_wrap", "cat_drinks", "cat_dessert"][index % 5]
                let name = cat.nameEn ?? cat.nameRu ?? "Category"
                return FoodCategory(
                    id: cat.id,
                    nameRu: cat.nameRu ?? name,
                    nameKk: cat.nameEn ?? name,
                    nameEn: name,
                    imageName: img,
                    iconUrl: cat.iconUrl
                )
            }
        } catch {
            return MockData.categories
        }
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
        paymentMethod: PaymentMethod
    ) async throws -> PlacedOrder {
        let orderReq = BackendCreateOrderRequest(
            cafeId: restaurantId,
            orderType: orderType.rawValue,
            paymentMethod: paymentMethod.rawValue,
            customerName: UserProfileManager.shared.profile.name.isEmpty ? "Guest" : UserProfileManager.shared.profile.name,
            customerPhone: UserProfileManager.shared.profile.phone,
            deliveryAddress: deliveryAddress,
            notes: "",
            items: items.map { BackendCreateOrderRequest.BackendOrderItemRequest(menuItemId: $0.menuItem.id, quantity: $0.quantity, options: $0.options.map { "\($0.groupId):\($0.optionId)" }) }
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
            estimatedDeliveryTime: estimatedTime
        )
        
        guard let url = URL(string: "\(baseURLString)/orders") else {
            return fallbackOrder
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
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
                        deliveryFee: deliveryFee,
                        discount: discount,
                        total: decoded.totalPrice ?? total,
                        address: deliveryAddress,
                        paymentMethod: paymentMethod.title,
                        orderType: orderType.rawValue,
                        status: decoded.status,
                        createdAt: Date(),
                        estimatedDeliveryTime: estimatedTime
                    )
                }
            }
        } catch {
            // Live backend unavailable, return local confirmed order
        }
        return fallbackOrder
    }
}
