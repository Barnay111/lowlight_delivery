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
