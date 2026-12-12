import SwiftUI

@main
struct CourierApp: App {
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
            MainView(backend: backend).id(ObjectIdentifier(backend))
        } else {
            LoginView()
        }
    }
}

struct MainView: View {
    @StateObject private var store: CourierStore
    // Debug launch argument `-courierTab 1` opens a tab directly (used for screenshots).
    @State private var tab = UserDefaults.standard.integer(forKey: "courierTab")

    init(backend: CourierBackend) {
        _store = StateObject(wrappedValue: CourierStore(backend: backend))
    }

    var body: some View {
        TabView(selection: $tab) {
            OrdersView()
                .tabItem { Label("Заказы", systemImage: "bicycle") }
                .badge(store.onShift ? store.available.count : 0)
                .tag(0)
            EarningsView()
                .tabItem { Label("Заработок", systemImage: "banknote") }
                .tag(1)
            ProfileView()
                .tabItem { Label("Профиль", systemImage: "person.crop.circle") }
                .tag(2)
        }
        .environmentObject(store)
        .onAppear { store.start() }
        .onDisappear { store.stop() }
    }
}
