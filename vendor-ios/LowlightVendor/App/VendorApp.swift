import SwiftUI

@main
struct VendorApp: App {
    @StateObject private var session = Session()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .tint(PColor.primary)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        if let backend = session.backend {
            MainView(backend: backend)
                .id(ObjectIdentifier(backend)) // fresh stores after switching between demo and live
        } else {
            LoginView()
        }
    }
}

struct MainView: View {
    @EnvironmentObject private var session: Session
    @StateObject private var orders: OrdersStore
    @StateObject private var menu: MenuStore
    // Debug launch argument `-vendorTab 1` opens a tab directly (used for screenshots).
    @State private var tab = UserDefaults.standard.integer(forKey: "vendorTab")

    init(backend: VendorBackend) {
        _orders = StateObject(wrappedValue: OrdersStore(backend: backend))
        _menu = StateObject(wrappedValue: MenuStore(backend: backend))
    }

    var body: some View {
        TabView(selection: $tab) {
            OrdersView()
                .tabItem { Label("Заказы", systemImage: "list.bullet.rectangle.portrait") }
                .badge(orders.pendingCount)
                .tag(0)
            HallView()
                .tabItem { Label("Зал", systemImage: "table.furniture") }
                .badge(orders.readyToServe.count)
                .tag(1)
            MenuEditorView()
                .tabItem { Label("Меню", systemImage: "fork.knife") }
                .tag(2)
            VenueView()
                .tabItem { Label("Заведение", systemImage: "storefront") }
                .tag(3)
        }
        .environmentObject(orders)
        .environmentObject(menu)
        .onAppear { orders.start() }
        .onDisappear { orders.stop() }
    }
}
