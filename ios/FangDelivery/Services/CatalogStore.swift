import Foundation
import Combine

/// Venues, menus and home categories loaded from the backend (GET /api/v1/catalog, PostgreSQL).
/// The last good response is kept on disk so the app opens with the catalog even offline.
@MainActor
final class CatalogStore: ObservableObject {
    static let shared = CatalogStore()

    enum Status { case loading, ready, error }

    @Published private(set) var restaurants: [Restaurant] = []
    @Published private(set) var categories: [FoodCategory] = []
    @Published private(set) var status: Status = .loading

    private let cacheURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("catalog_cache.json")

    private init() {
        if let data = try? Data(contentsOf: cacheURL), let dto = try? JSONDecoder().decode(CatalogDTO.self, from: data) {
            apply(dto)
        }
    }

    func refresh() async {
        if restaurants.isEmpty { status = .loading }
        guard let url = URL(string: "\(APIClient.shared.baseURL)/catalog") else { return }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let dto = try JSONDecoder().decode(CatalogDTO.self, from: data)
            apply(dto)
            try? data.write(to: cacheURL, options: .atomic)
        } catch {
            if restaurants.isEmpty { status = .error }
        }
    }

    func restaurant(id: String) -> Restaurant? { restaurants.first { $0.id == id } }

    /// Venue delivery prices for the (non-isolated) pricing service; written only on the main actor
    nonisolated(unsafe) static var deliveryFees: [String: Double] = [:]

    /// "/catalog/x.jpg" → absolute URL on the backend host
    static func absolute(_ path: String?) -> String {
        guard let path, !path.isEmpty else { return "" }
        if path.hasPrefix("http") { return path }
        var root = APIClient.shared.baseURL
        if let r = root.range(of: "/api/") { root = String(root[..<r.lowerBound]) }
        return root + path
    }

    private func apply(_ dto: CatalogDTO) {
        categories = dto.categories.map {
            FoodCategory(id: $0.id, nameRu: $0.nameRu ?? "", nameKk: $0.nameKk ?? "", nameEn: $0.nameEn ?? "",
                         imageName: Self.absolute($0.imageUrl))
        }
        restaurants = dto.restaurants.map { r in
            let sections = Dictionary(uniqueKeysWithValues: r.sections.map { ($0.id, $0) })
            return Restaurant(
                id: r.id,
                name: r.name,
                rating: r.rating ?? 0,
                reviewsCount: r.reviewsCount,
                deliveryTimeMin: r.deliveryTimeMin ?? 30,
                deliveryTimeMax: r.deliveryTimeMax ?? 40,
                cuisineTypeRu: r.cuisineRu ?? "",
                cuisineTypeKk: r.cuisineKk ?? "",
                cuisineTypeEn: r.cuisineEn ?? "",
                imageUrl: Self.absolute(r.imageUrl),
                bannerUrl: Self.absolute(r.bannerUrl),
                address: r.address ?? "",
                city: r.city ?? "Алматы",
                deliveryFee: r.deliveryFee ?? 600,
                freeDeliveryThreshold: r.freeDeliveryThreshold ?? 6000,
                isOpen: r.open,
                tags: r.tags,
                menuItems: r.menuItems.map { m in
                    let s = m.sectionId.flatMap { sections[$0] }
                    return FoodMenuItem(
                        id: m.id, restaurantId: r.id, categoryId: m.categoryKey ?? "",
                        nameRu: m.nameRu ?? "", nameKk: m.nameKk ?? "", nameEn: m.nameEn ?? "",
                        descriptionRu: m.descriptionRu ?? "", descriptionKk: m.descriptionKk ?? "", descriptionEn: m.descriptionEn ?? "",
                        price: m.price, originalPrice: m.originalPrice, rating: m.rating ?? 0, reviewsCount: m.reviewsCount,
                        imageUrl: Self.absolute(m.imageUrl), isPopular: m.popular, preparationTime: m.preparationTime,
                        sectionRu: s?.nameRu, sectionKk: s?.nameKk, sectionEn: s?.nameEn,
                        weight: m.weight, optionsEnabled: m.optionsEnabled
                    )
                },
                backendId: r.uuid,
                phone: r.phone,
                workingHours: r.workingHours,
                loyalty: r.loyalty,
                deliveryEnabled: r.deliveryEnabled,
                deliveryByVenue: r.deliveryByVenue
            )
        }
        Self.deliveryFees = Dictionary(uniqueKeysWithValues: restaurants.map { ($0.id, $0.deliveryFee) })
        status = .ready
    }
}

// MARK: - Wire format of GET /api/v1/catalog
private struct CatalogDTO: Decodable {
    struct Category: Decodable { let id: String; let nameKk, nameRu, nameEn, imageUrl, emoji: String? }
    struct Section: Decodable { let id: String; let nameKk, nameRu, nameEn: String? }
    struct Item: Decodable {
        let id: String
        let sectionId, categoryKey, nameKk, nameRu, nameEn, descriptionKk, descriptionRu, descriptionEn, imageUrl, weight: String?
        let price: Double
        let originalPrice, rating: Double?
        let reviewsCount: Int
        let popular, optionsEnabled: Bool
        let preparationTime: Int?
    }
    struct Venue: Decodable {
        let id: String
        let uuid: String?
        let name: String
        let rating: Double?
        let reviewsCount: Int
        let deliveryTimeMin, deliveryTimeMax: Int?
        let cuisineKk, cuisineRu, cuisineEn, imageUrl, bannerUrl, address, city, phone: String?
        let workingHours: [WorkingDay]?
        let loyalty: VenueLoyalty?
        let deliveryFee, freeDeliveryThreshold: Double?
        let deliveryEnabled, deliveryByVenue: Bool?
        let open: Bool
        let tags: [String]
        let sections: [Section]
        let menuItems: [Item]
    }
    let categories: [Category]
    let restaurants: [Venue]
}
