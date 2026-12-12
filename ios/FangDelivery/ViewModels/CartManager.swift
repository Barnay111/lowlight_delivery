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
    /// A dish from another venue waiting for "start a new cart?" (one cart = one venue's order)
    struct PendingAdd {
        let menuItem: FoodMenuItem
        let restaurant: Restaurant
        let quantity: Int
        let options: [SelectedDishOption]?
        /// Asked from the dish sheet (the sheet shows the question), not the menu
        let fromSheet: Bool
        let onAdded: (() -> Void)?
    }
    @Published var pendingVenueSwitch: PendingAdd? = nil

    /// Pay part of the order with this venue's bonuses (as much as the venue allows)
    @Published var useBonuses: Bool = false
    @Published var orderType: OrderType = .delivery {
        didSet { UserDefaults.standard.set(orderType.rawValue, forKey: "order_type_v1") }
    }
    
    init() {
        if let raw = UserDefaults.standard.string(forKey: "order_type_v1"), let saved = OrderType(rawValue: raw) {
            orderType = saved
        }
    }
    
    
    // MARK: - Calculations
    var subtotal: Double {
        return items.reduce(0) { $0 + $1.totalItemPrice }
    }
    
    /// Taxi-style quote: active restaurant -> selected delivery address
    var deliveryQuoteState: DeliveryQuoteState? {
        DeliveryPricingService.shared.state(
            restaurantId: activeRestaurantId,
            address: LocationManager.shared.selectedAddress,
            subtotal: subtotal
        )
    }
    
    @MainActor func refreshDeliveryQuote() {
        DeliveryPricingService.shared.requestQuote(
            restaurantId: activeRestaurantId,
            address: LocationManager.shared.selectedAddress,
            subtotal: subtotal
        )
    }
    
    /// Delivery fee actually charged: distance-based for delivery, free for pickup
    var appliedDeliveryFee: Double {
        guard orderType == .delivery else { return 0 }
        return deliveryQuoteState?.fee ?? 0
    }
    
    /// Surcharge for a basket below the server's small-order threshold (delivery only)
    var appliedSmallOrderFee: Double {
        guard orderType == .delivery else { return 0 }
        return deliveryQuoteState?.quote?.smallOrderFee ?? 0
    }

    /// Delivery orders can be placed only once the price is known and the address is in the zone
    var canPlaceOrder: Bool {
        guard !items.isEmpty else { return false }
        return orderType == .pickup || deliveryQuoteState?.fee != nil
    }
    
    @MainActor var activeRestaurant: Restaurant? {
        CatalogStore.shared.restaurants.first { $0.id == activeRestaurantId }
    }
    
    var discount: Double {
        guard !items.isEmpty else { return 0 }
        return fixedDiscount
    }
    
    var total: Double {
        guard !items.isEmpty else { return 0 }
        let calculated = subtotal + appliedDeliveryFee + appliedSmallOrderFee - discount
        return max(0, calculated)
    }
    
    /// Bonuses taken off this order; 0 unless the client switched them on
    @MainActor var bonusToSpend: Double {
        guard useBonuses, !items.isEmpty, let restaurant = activeRestaurant else { return 0 }
        return LoyaltyManager.shared.maxRedeemable(restaurant: restaurant, itemsTotal: subtotal)
    }

    /// Bonuses this order will earn after delivery (on the food actually paid for, as the server counts)
    @MainActor var bonusToEarn: Double {
        guard !items.isEmpty, let rules = activeRestaurant?.loyalty else { return 0 }
        return rules.bonusToEarn(itemsTotal: subtotal, bonusSpent: bonusToSpend)
    }

    /// What the client pays: total minus bonuses
    @MainActor var totalToPay: Double {
        max(0, total - bonusToSpend)
    }

    var totalItemCount: Int {
        items.reduce(0) { $0 + $1.quantity }
    }
    
    // MARK: - Actions
    /// Adds a dish. A dish from another venue is not added right away: the cart holds one venue's
    /// order, so the client is asked first (see `pendingVenueSwitch`) and nothing is lost silently.
    /// Returns false when the question is pending; `onAdded` then runs once the client agrees.
    @discardableResult
    func addItem(_ menuItem: FoodMenuItem, restaurant: Restaurant, quantity: Int = 1, options: [SelectedDishOption]? = nil,
                 fromSheet: Bool = false, onAdded: (() -> Void)? = nil) -> Bool {
        if activeRestaurantId != restaurant.id && !items.isEmpty {
            pendingVenueSwitch = PendingAdd(menuItem: menuItem, restaurant: restaurant, quantity: quantity,
                                            options: options, fromSheet: fromSheet, onAdded: onAdded)
            return false
        }
        // Quick "+" add: use the default choice of every required group
        let options = options ?? DishOptionsCatalog.defaultSelection(for: menuItem)
        activeRestaurantId = restaurant.id
        activeRestaurantName = restaurant.name
        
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
        return true
    }
    
    /// "Start a new cart": drop the other venue's dishes and add the waiting one
    func confirmVenueSwitch() {
        guard let p = pendingVenueSwitch else { return }
        pendingVenueSwitch = nil
        items.removeAll()
        useBonuses = false
        addItem(p.menuItem, restaurant: p.restaurant, quantity: p.quantity, options: p.options)
        p.onAdded?()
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
    
    /// Menu "−": takes one off the most recently added line of this dish
    func decrementLast(menuItemId: String) {
        if let item = items.last(where: { $0.menuItem.id == menuItemId }) {
            decrement(item: item)
        }
    }

    func removeItem(id: UUID) {
        items.removeAll(where: { $0.id == id })
    }
    
    func clearCart() {
        items.removeAll()
        useBonuses = false
    }
    
    func countFor(menuItemId: String) -> Int {
        items.filter { $0.menuItem.id == menuItemId }.reduce(0) { $0 + $1.quantity }
    }
}

// MARK: - "Start a new cart?" when adding a dish from another venue
private struct VenueSwitchAlert: ViewModifier {
    /// The dish sheet and the menu each show only the questions they asked,
    /// so the alert never tries to appear under an open sheet
    let fromSheet: Bool
    @ObservedObject var cart = CartManager.shared

    private var isPresented: Binding<Bool> {
        Binding(
            get: { cart.pendingVenueSwitch?.fromSheet == fromSheet },
            set: { if !$0, cart.pendingVenueSwitch?.fromSheet == fromSheet { cart.pendingVenueSwitch = nil } }
        )
    }

    func body(content: Content) -> some View {
        content.alert(tr("cart_switch_title"), isPresented: isPresented) {
            Button(tr("cart_switch_confirm"), role: .destructive) { cart.confirmVenueSwitch() }
            Button(tr("cancel"), role: .cancel) { cart.pendingVenueSwitch = nil }
        } message: {
            Text(String(format: tr("cart_switch_message"),
                        cart.activeRestaurantName, cart.pendingVenueSwitch?.restaurant.name ?? ""))
        }
    }
}

extension View {
    func venueSwitchAlert(fromSheet: Bool) -> some View { modifier(VenueSwitchAlert(fromSheet: fromSheet)) }
}
