import SwiftUI

// MARK: - Tab Type
enum AppTab: Int, CaseIterable {
    case home = 0
    case search = 1
    case favorites = 2
    case cart = 3
    case profile = 4
    
    var title: String {
        switch self {
        case .home: return tr("tab_home")
        case .search: return tr("tab_search")
        case .favorites: return tr("tab_favorites")
        case .cart: return tr("tab_cart")
        case .profile: return tr("tab_profile")
        }
    }
    
    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .favorites: return "heart"
        case .cart: return "cart"
        case .profile: return "person"
        }
    }
}

// MARK: - Custom Bottom Tab Bar (matching Screenshot 1, 2, 3, 4, 5)
struct CustomTabBar: View {
    @Binding var selectedTab: AppTab
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedTab = tab
                    }
                }) {
                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab == .favorites && selectedTab == .favorites ? "heart.fill" : tab.iconName)
                                .font(.system(size: 20))
                                .foregroundColor(selectedTab == tab ? AppColor.primary : AppColor.textSecondary)
                                .frame(height: 24)
                            
                            // Badge for Cart
                            if tab == .cart && cartManager.totalItemCount > 0 {
                                Text("\(cartManager.totalItemCount)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(AppColor.primary)
                                    .clipShape(Capsule())
                                    .offset(x: 10, y: -4)
                            }
                        }
                        
                        Text(tab.title)
                            .font(.system(size: 11, weight: selectedTab == tab ? .semibold : .regular))
                            .foregroundColor(selectedTab == tab ? AppColor.primary : AppColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 24)
        .background(
            AppColor.cardBackground
                .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: -3)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - Main Tab View Container
struct MainTabView: View {
    @State private var selectedTab: AppTab = .home
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case .home:
                    HomeScreen(onNavigateToSearch: {
                        selectedTab = .search
                    })
                case .search:
                    SearchDiscoveryScreen()
                case .favorites:
                    FavoritesScreen()
                case .cart:
                    CartScreen(onExploreFood: {
                        selectedTab = .home
                    })
                case .profile:
                    ProfileScreen()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            // Bottom Tab Bar
            CustomTabBar(selectedTab: $selectedTab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SwitchToCartTab"))) { _ in
            selectedTab = .cart
        }
    }
}
