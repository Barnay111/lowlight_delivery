import Foundation
import SwiftUI
import Combine

final class CartManager: ObservableObject {
    static let shared = CartManager()
    
    @Published var items: [CartItem] = []
    @Published var discountCode: String = "FIRST30"
    @Published var deliveryFee: Double = 700.0
    @Published var fixedDiscount: Double = 1000.0
    @Published var activeRestaurantId: String = "rest_bk"
    @Published var activeRestaurantName: String = "The Burger King"
    
    init() {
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
        self.deliveryFee = 700.0
        self.fixedDiscount = 1000.0
    }
    
    // MARK: - Calculations
    var subtotal: Double {
        return items.reduce(0) { $0 + ($1.menuItem.price * Double($1.quantity)) }
    }
    
    var discount: Double {
        guard !items.isEmpty else { return 0 }
        return fixedDiscount
    }
    
    var total: Double {
        guard !items.isEmpty else { return 0 }
        let calculated = subtotal + deliveryFee - discount
        return max(0, calculated)
    }
    
    var totalItemCount: Int {
        items.reduce(0) { $0 + $1.quantity }
    }
    
    // MARK: - Actions
    func addItem(_ menuItem: FoodMenuItem, restaurant: Restaurant) {
        if activeRestaurantId != restaurant.id && !items.isEmpty {
            // New restaurant: reset or switch
            items.removeAll()
            activeRestaurantId = restaurant.id
            activeRestaurantName = restaurant.name
        } else {
            activeRestaurantId = restaurant.id
            activeRestaurantName = restaurant.name
        }
        
        if let index = items.firstIndex(where: { $0.menuItem.id == menuItem.id }) {
            items[index].quantity += 1
        } else {
            items.append(CartItem(
                menuItem: menuItem,
                quantity: 1,
                restaurantId: restaurant.id,
                restaurantName: restaurant.name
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
