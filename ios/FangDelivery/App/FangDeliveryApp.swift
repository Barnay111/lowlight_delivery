import SwiftUI

@main
struct FangDeliveryApp: App {
    init() {
        // Configure standard appearance
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = UIColor(red: 255/255, green: 90/255, blue: 31/255, alpha: 1.0)
    }
    
    var body: some Scene {
        WindowGroup {
            AuthGate()
                .task {
                    await CatalogStore.shared.refresh()
                    await LoyaltyManager.shared.refresh()
                    #if DEBUG
                    // Testing aid: `-demoEmail <email> -demoPassword <password>` signs in (registers if new).
                    if AuthManager.shared.user == nil,
                       let email = UserDefaults.standard.string(forKey: "demoEmail"),
                       let password = UserDefaults.standard.string(forKey: "demoPassword") {
                        if await AuthManager.shared.signIn(identifier: email, password: password, isPhone: false) != nil {
                            _ = await AuthManager.shared.signUp(identifier: email, password: password, isPhone: false)
                        }
                    }
                    // Testing aid: `-demoCart rest_bk -demoQty 2` fills the cart with that venue's first dish.
                    if let key = UserDefaults.standard.string(forKey: "demoCart"),
                       let restaurant = CatalogStore.shared.restaurants.first(where: { $0.id == key }),
                       let dish = restaurant.menuItems.first {
                        let qty = max(1, UserDefaults.standard.integer(forKey: "demoQty"))
                        CartManager.shared.addItem(dish, restaurant: restaurant, quantity: qty)
                    }
                    #endif
                }
                .preferredColorScheme(.light)
        }
    }
}

/// Login screen until there is a session, then the app
private struct AuthGate: View {
    @ObservedObject private var auth = AuthManager.shared

    var body: some View {
        Group {
            if auth.user == nil { AuthScreen().transition(.opacity) }
            else { MainTabView().transition(.opacity) }
        }
        .animation(.easeInOut(duration: 0.25), value: auth.user == nil)
    }
}
