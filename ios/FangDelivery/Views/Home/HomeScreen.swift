import SwiftUI

struct HomeScreen: View {
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @ObservedObject var cartManager = CartManager.shared
    @StateObject private var apiClient = APIClient.shared
    
    @State private var searchText = ""
    @State private var selectedCategoryId: String? = nil
    @ObservedObject private var catalog = CatalogStore.shared
    private var restaurants: [Restaurant] { catalog.restaurants }
    private var categories: [FoodCategory] { catalog.categories }
    @State private var selectedRestaurant: Restaurant? = nil
    @State private var showAddressPicker = false
    @State private var showNotifications = false
    
    var onNavigateToSearch: () -> Void = {}
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        // Top Location & Notification Bar (Screenshot 1)
                        topHeaderBar
                        
                        // Delivery / Pickup switch
                        OrderTypeToggle()
                        
                        // Search Bar
                        SearchBarView(text: $searchText, placeholder: tr("search_placeholder"))
                            .onTapGesture {
                                onNavigateToSearch()
                            }
                        
                        // 30% OFF Promo Banner (Screenshot 1)
                        PromoBannerView(onOrderNow: {
                            if let bk = restaurants.first(where: { $0.id == "rest_bk" }) {
                                selectedRestaurant = bk
                            }
                        })
                        
                        // Categories Strip (Screenshot 1)
                        CategoriesView(
                            categories: categories,
                            selectedCategoryId: $selectedCategoryId,
                            onSeeAll: onNavigateToSearch
                        )
                        
                        // Popular Restaurants Section (Screenshot 1)
                        popularRestaurantsSection
                    }
                    .padding(.horizontal, AppMetrics.defaultPadding)
                    .padding(.bottom, 90) // tab bar inset
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $selectedRestaurant) { restaurant in
                RestaurantDetailScreen(restaurant: restaurant)
            }
            .sheet(isPresented: $showAddressPicker) {
                AddressPickerSheet()
            }
        }
    }
    
    // MARK: - Header
    private var topHeaderBar: some View {
        HStack {
            if cartManager.orderType == .delivery {
                Button(action: { showAddressPicker = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 16))
                            .foregroundColor(AppColor.primary)
                        
                        Text(locationManager.shortDisplay)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(AppColor.textPrimary)
                            .lineLimit(1)
                        
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "bag")
                        .font(.system(size: 16))
                        .foregroundColor(AppColor.primary)
                    
                    Text(tr("pickup_header"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textPrimary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Quick Language Dropdown
            Menu {
                ForEach(AppLanguage.allCases) { lang in
                    Button(action: {
                        localizationManager.setLanguage(lang)
                    }) {
                        HStack {
                            Text("\(lang.flag) \(lang.title)")
                            if localizationManager.currentLanguage == lang {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(localizationManager.currentLanguage.flag)
                        .font(.system(size: 14))
                    Text(localizationManager.currentLanguage.rawValue.uppercased())
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(AppColor.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppColor.cardBackground)
                .clipShape(Capsule())
                .cardShadow()
            }
            
            Button(action: { showNotifications.toggle() }) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(.system(size: 20))
                        .foregroundColor(AppColor.textPrimary)
                    
                    Circle()
                        .fill(AppColor.primary)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: -2)
                }
                .padding(8)
                .background(AppColor.cardBackground)
                .clipShape(Circle())
                .cardShadow()
            }
        }
        .padding(.top, 4)
    }
    
    // MARK: - Popular Restaurants Section
    private var popularRestaurantsSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text(tr("popular_restaurants"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                
                Spacer()
                
                Button(action: onNavigateToSearch) {
                    Text(tr("see_all"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColor.primary)
                }
            }
            
            if restaurants.isEmpty {
                VStack(spacing: 14) {
                    if catalog.status == .error {
                        Text(tr("catalog_error"))
                            .font(.system(size: 15))
                            .foregroundColor(AppColor.textSecondary)
                            .multilineTextAlignment(.center)
                        Button(tr("retry_btn")) { Task { await catalog.refresh() } }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 24).padding(.vertical, 10)
                            .background(AppColor.primary)
                            .clipShape(Capsule())
                    } else {
                        ProgressView().tint(AppColor.primary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            }

            VStack(spacing: 12) {
                ForEach(filteredRestaurants) { rest in
                    RestaurantCardView(restaurant: rest) {
                        selectedRestaurant = rest
                    }
                }
            }
        }
    }
    
    private var filteredRestaurants: [Restaurant] {
        if let catId = selectedCategoryId {
            return restaurants.filter { $0.menuItems.contains { $0.categoryId == catId } }
        }
        return restaurants
    }
}
