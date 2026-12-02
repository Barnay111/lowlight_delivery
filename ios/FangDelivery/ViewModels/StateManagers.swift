import CoreLocation
import Foundation
import Combine

final class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()
    
    @Published var favoriteRestaurantIds: Set<String> = ["rest_bk"]
    
    func toggleFavorite(restaurantId: String) {
        if favoriteRestaurantIds.contains(restaurantId) {
            favoriteRestaurantIds.remove(restaurantId)
        } else {
            favoriteRestaurantIds.insert(restaurantId)
        }
    }
    
    func isFavorite(restaurantId: String) -> Bool {
        favoriteRestaurantIds.contains(restaurantId)
    }
}

struct SavedAddress: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var label: String
    var address: String
    /// Exact point chosen on the map (nil when typed by hand)
    var latitude: Double? = nil
    var longitude: Double? = nil
}

final class LocationManager: ObservableObject {
    static let shared = LocationManager()
    
    private let addressesKey = "saved_addresses_v1"
    private let selectedKey = "selected_address_id_v1"
    
    @Published var savedAddresses: [SavedAddress] {
        didSet { persist() }
    }
    @Published var selectedId: UUID? {
        didSet { persist() }
    }
    
    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: addressesKey),
           let decoded = try? JSONDecoder().decode([SavedAddress].self, from: data),
           !decoded.isEmpty {
            savedAddresses = decoded
        } else {
            savedAddresses = [
                SavedAddress(label: "Дом", address: "Алматы, пр. Достык, 148"),
                SavedAddress(label: "Работа", address: "Алматы, пр. Аль-Фараби, 77/7"),
                SavedAddress(label: "Другое", address: "Алматы, ул. Розыбакиева, 247")
            ]
        }
        if let idString = defaults.string(forKey: selectedKey), let id = UUID(uuidString: idString) {
            selectedId = id
        } else {
            selectedId = nil
        }
        if selected == nil { selectedId = savedAddresses.first?.id }
    }
    
    var selected: SavedAddress? {
        savedAddresses.first { $0.id == selectedId }
    }
    
    var selectedAddress: String { selected?.address ?? "" }
    var label: String { selected?.label ?? "" }
    
    /// Header text: street part without the city, e.g. "пр. Достык, 148"
    var shortDisplay: String {
        guard let address = selected?.address else { return tr("add_address") }
        let parts = address.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count > 1 { return parts.dropFirst().joined(separator: ", ") }
        return address
    }
    
    func select(_ item: SavedAddress) {
        selectedId = item.id
    }
    
    func save(_ item: SavedAddress) {
        if let lat = item.latitude, let lon = item.longitude {
            DeliveryPricingService.shared.rememberCoordinate(
                CLLocationCoordinate2D(latitude: lat, longitude: lon),
                for: item.address
            )
        }
        if let index = savedAddresses.firstIndex(where: { $0.id == item.id }) {
            savedAddresses[index] = item
        } else {
            savedAddresses.append(item)
            selectedId = item.id
        }
    }
    
    func delete(_ item: SavedAddress) {
        savedAddresses.removeAll { $0.id == item.id }
        if selectedId == item.id { selectedId = savedAddresses.first?.id }
    }
    
    private func persist() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(savedAddresses) {
            defaults.set(data, forKey: addressesKey)
        }
        defaults.set(selectedId?.uuidString, forKey: selectedKey)
    }
}

// MARK: - User Profile (persisted locally)
struct UserProfile: Codable, Equatable {
    var name: String
    var phone: String
    var email: String

    static let empty = UserProfile(name: "", phone: "", email: "")
}

final class UserProfileManager: ObservableObject {
    static let shared = UserProfileManager()
    private let storageKey = "user_profile_v1"

    @Published private(set) var profile: UserProfile

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(UserProfile.self, from: data) {
            profile = saved
        } else {
            profile = .empty
        }
    }

    func update(_ newProfile: UserProfile) {
        profile = UserProfile(
            name: newProfile.name.trimmingCharacters(in: .whitespacesAndNewlines),
            phone: newProfile.phone.trimmingCharacters(in: .whitespacesAndNewlines),
            email: newProfile.email.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
