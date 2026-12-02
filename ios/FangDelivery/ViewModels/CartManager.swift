import Foundation
import SwiftUI
import Combine

final class CartManager: ObservableObject {
    static let shared = CartManager()
    
    @Published var items: [CartItem] = []
    @Published var discountCode: String = "FIRST30"
    @Published var fixedDiscount: Double = 1000.0
    @Published var activeRestaurantId: String = "rest_bk"
    @Published var activeRestaurantName: String = "The Burger King"
    @Published var orderType: OrderType = .delivery {
        didSet { UserDefaults.standard.set(orderType.rawValue, forKey: "order_type_v1") }
    }
    
    init() {
        if let raw = UserDefaults.standard.string(forKey: "order_type_v1"), let saved = OrderType(rawValue: raw) {
            orderType = saved
        }
        populateInitialMockCart()
    }
    
    /// Pre-populates the cart to exactly mirror Screenshot 4 and Screenshot 5
    func populateInitialMockCart() {
        guard let bkBurger = MockData.burgerKingMenu.first else { return }
        // 3 items as displayed in Screenshot 4
        self.items = [
            CartItem(menuItem: bkBurger, quantity: 1, restaurantId: "rest_bk", restaurantName: "The Burger King"),
            CartItem(menuItem: bkBurger, quantity: 1, restaurantId: "rest_bk", restaurantName: "The Burger King"),
            CartItem(menuItem: bkBurger, quantity: 1, restaurantId: "rest_bk", restaurantName: "The Burger King")
        ]
        self.activeRestaurantId = "rest_bk"
        self.activeRestaurantName = "The Burger King"
        self.fixedDiscount = 1000.0
    }
    
    // MARK: - Calculations
    var subtotal: Double {
        return items.reduce(0) { $0 + $1.totalItemPrice }
    }
    
    /// Taxi-style quote: active restaurant -> selected delivery address
    var deliveryQuoteState: DeliveryQuoteState? {
        DeliveryPricingService.shared.state(
            restaurantId: activeRestaurantId,
            address: LocationManager.shared.selectedAddress
        )
    }
    
    func refreshDeliveryQuote() {
        DeliveryPricingService.shared.requestQuote(
            restaurantId: activeRestaurantId,
            address: LocationManager.shared.selectedAddress
        )
    }
    
    /// Delivery fee actually charged: distance-based for delivery, free for pickup
    var appliedDeliveryFee: Double {
        guard orderType == .delivery else { return 0 }
        return deliveryQuoteState?.fee ?? 0
    }
    
    /// Delivery orders can be placed only once the price is known and the address is in the zone
    var canPlaceOrder: Bool {
        guard !items.isEmpty else { return false }
        return orderType == .pickup || deliveryQuoteState?.fee != nil
    }
    
    var activeRestaurant: Restaurant? {
        MockData.restaurants.first { $0.id == activeRestaurantId }
    }
    
    var discount: Double {
        guard !items.isEmpty else { return 0 }
        return fixedDiscount
    }
    
    var total: Double {
        guard !items.isEmpty else { return 0 }
        let calculated = subtotal + appliedDeliveryFee - discount
        return max(0, calculated)
    }
    
    var totalItemCount: Int {
        items.reduce(0) { $0 + $1.quantity }
    }
    
    // MARK: - Actions
    func addItem(_ menuItem: FoodMenuItem, restaurant: Restaurant, quantity: Int = 1, options: [SelectedDishOption]? = nil) {
        // Quick "+" add: use the default choice of every required group
        let options = options ?? DishOptionsCatalog.defaultSelection(for: menuItem)
        if activeRestaurantId != restaurant.id && !items.isEmpty {
            // New restaurant: reset or switch
            items.removeAll()
            activeRestaurantId = restaurant.id
            activeRestaurantName = restaurant.name
        } else {
            activeRestaurantId = restaurant.id
            activeRestaurantName = restaurant.name
        }
        
        // Same dish with the same options → one cart line
        if let index = items.firstIndex(where: { $0.menuItem.id == menuItem.id && $0.options == options }) {
            items[index].quantity += quantity
        } else {
            items.append(CartItem(
                menuItem: menuItem,
                quantity: quantity,
                restaurantId: restaurant.id,
                restaurantName: restaurant.name,
                options: options
            ))
        }
    }
    
    func increment(item: CartItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index].quantity += 1
        }
    }
    
    func decrement(item: CartItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            if items[index].quantity > 1 {
                items[index].quantity -= 1
            } else {
                items.remove(at: index)
            }
        }
    }
    
    func removeItem(id: UUID) {
        items.removeAll(where: { $0.id == id })
    }
    
    func clearCart() {
        items.removeAll()
    }
    
    func countFor(menuItemId: String) -> Int {
        items.filter { $0.menuItem.id == menuItemId }.reduce(0) { $0 + $1.quantity }
    }
}
