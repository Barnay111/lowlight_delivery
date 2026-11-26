import SwiftUI

@main
struct FangDeliveryApp: App {
    init() {
        // Configure standard appearance
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = UIColor(red: 255/255, green: 90/255, blue: 31/255, alpha: 1.0)
    }
    
    var body: some Scene {
        WindowGroup {
            MainTabView()
                .preferredColorScheme(.light)
        }
    }
}
