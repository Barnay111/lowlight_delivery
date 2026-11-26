import SwiftUI

struct HomeScreen: View {
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @StateObject private var apiClient = APIClient.shared
    
    @State private var searchText = ""
    @State private var selectedCategoryId: String? = nil
    @State private var restaurants: [Restaurant] = MockData.restaurants
    @State private var categories: [FoodCategory] = MockData.categories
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
                addressSelectionSheet
            }
        }
    }
    
    // MARK: - Header
    private var topHeaderBar: some View {
        HStack {
            Button(action: { showAddressPicker = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 16))
                        .foregroundColor(AppColor.primary)
                    
                    Text(locationManager.shortDisplay)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textPrimary)
                    
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppColor.textSecondary)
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
            if catId == "cat_burger" {
                return restaurants.filter { $0.cuisineTypeEn.contains("Burger") }
            } else if catId == "cat_pizza" {
                return restaurants.filter { $0.cuisineTypeEn.contains("Pizza") }
            }
        }
        return restaurants
    }
    
    // MARK: - Address Sheet
    private var addressSelectionSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("saved_addresses"))
                .font(.system(size: 18, weight: .bold))
                .padding(.top, 20)
            
            ForEach(locationManager.savedAddresses, id: \.address) { item in
                Button(action: {
                    locationManager.selectAddress(label: item.label, address: item.address)
                    showAddressPicker = false
                }) {
                    HStack(spacing: 14) {
                        Image(systemName: item.label == "Home" ? "house.fill" : "briefcase.fill")
                            .foregroundColor(AppColor.primary)
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.label)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                            Text(item.address)
                                .font(.system(size: 13))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        
                        Spacer()
                        
                        if locationManager.selectedAddress == item.address {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(AppColor.primary)
                        }
                    }
                    .padding()
                    .background(AppColor.cardBackground)
                    .cornerRadius(12)
                    .cardShadow()
                }
            }
            
            Spacer()
        }
        .padding()
        .presentationDetents([.fraction(0.4)])
    }
}
