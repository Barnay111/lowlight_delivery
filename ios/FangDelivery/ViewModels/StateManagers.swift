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

final class LocationManager: ObservableObject {
    static let shared = LocationManager()
    
    @Published var selectedAddress: String = "Алматы, пр. Достык, 148"
    @Published var label: String = "Дом"
    @Published var shortDisplay: String = "Алматы, Медеу"
    
    let savedAddresses: [(label: String, address: String)] = [
        ("Дом", "Алматы, пр. Достык, 148"),
        ("Работа", "Алматы, пр. Аль-Фараби, 77/7"),
        ("Другое", "Алматы, ул. Розыбакиева, 247")
    ]
    
    func selectAddress(label: String, address: String) {
        self.label = label
        self.selectedAddress = address
        self.shortDisplay = address.components(separatedBy: ",").first ?? address
    }
}
