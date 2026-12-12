import SwiftUI

// MARK: - Cuisine Types Filter Definition
enum CuisineFilter: String, CaseIterable, Identifiable {
    case all = "cuisine_all"
    case pizza = "cuisine_pizza"
    case burgers = "cuisine_burgers"
    case korean = "cuisine_korean"
    case italian = "cuisine_italian"
    case japanese = "cuisine_japanese"
    case asian = "cuisine_asian"
    case chicken = "cuisine_chicken"
    case coffee = "cuisine_coffee"
    case dessert = "cuisine_dessert"
    case mexican = "cuisine_mexican"
    case eastern = "cuisine_eastern"
    case sandwiches = "cuisine_sandwiches"
    
    var id: String { rawValue }
    
    
    func matches(restaurant: Restaurant) -> Bool {
        switch self {
        case .all:
            return true
        case .pizza:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Pizza") ||
                   restaurant.name.localizedCaseInsensitiveContains("Pizza") ||
                   restaurant.menuItems.contains { $0.categoryId == "cat_pizza" }
        case .burgers:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Burger") ||
                   restaurant.name.localizedCaseInsensitiveContains("Burger") ||
                   restaurant.menuItems.contains { $0.categoryId == "cat_burger" }
        case .korean:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Korean") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Корей") ||
                   restaurant.name.localizedCaseInsensitiveContains("Korean") ||
                   restaurant.name.localizedCaseInsensitiveContains("Chon") ||
                   restaurant.name.localizedCaseInsensitiveContains("Bapsang")
        case .italian:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Italian") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Итальян") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Pizza")
        case .japanese:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Japanese") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Япон") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Sushi") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Udon")
        case .asian:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Asian") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Wok") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Chinese") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Азиат") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Китай")
        case .chicken:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Chicken") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Wings") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Куриц")
        case .coffee:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Coffee") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Кофе")
        case .dessert:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Dessert") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Bakery") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Десерт") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Выпеч")
        case .mexican:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Mexican") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Taco") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Мексикан")
        case .eastern:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Turkish") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Kebab") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Восточ")
        case .sandwiches:
            return restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Sandwich") ||
                   restaurant.cuisineTypeEn.localizedCaseInsensitiveContains("Sub") ||
                   restaurant.cuisineTypeRu.localizedCaseInsensitiveContains("Сэндвич")
        }
    }
}

// MARK: - Search & Discovery Screen with Food Cuisine Filters
struct SearchDiscoveryScreen: View {
    @State private var searchText = ""
    @State private var selectedCuisine: CuisineFilter = .all
    @ObservedObject private var catalog = CatalogStore.shared
    private var restaurants: [Restaurant] { catalog.restaurants }
    @State private var selectedRestaurant: Restaurant? = nil
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background
                    .ignoresSafeArea()
                
                VStack(spacing: 12) {
                    // Search Bar at Top
                    SearchBarView(text: $searchText, placeholder: tr("search_placeholder"))
                        .padding(.horizontal, AppMetrics.defaultPadding)
                        .padding(.top, 8)
                    
                    // Food Cuisine Filters Row (Pizza, Burgers, Korean, Italian, Japanese, etc.)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(CuisineFilter.allCases) { filter in
                                Button(action: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        selectedCuisine = filter
                                    }
                                }) {
                                    Text(tr(filter.rawValue))
                                        .font(.system(size: 13, weight: selectedCuisine == filter ? .semibold : .medium))
                                    .foregroundColor(selectedCuisine == filter ? .white : AppColor.textPrimary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        selectedCuisine == filter ? AppColor.primary : AppColor.cardBackground
                                    )
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(selectedCuisine == filter ? Color.clear : Color.black.opacity(0.06), lineWidth: 1)
                                    )
                                    .shadow(color: Color.black.opacity(selectedCuisine == filter ? 0.08 : 0.02), radius: 3, x: 0, y: 1)
                                }
                            }
                        }
                        .padding(.horizontal, AppMetrics.defaultPadding)
                    }
                    
                    // Found items counter
                    Text(String(format: tr("found_places_count"), filteredRestaurants.count))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, AppMetrics.defaultPadding)
                    
                    // List of Filtered Restaurant Cards
                    if filteredRestaurants.isEmpty {
                        emptyFilterStateView
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredRestaurants) { rest in
                                    RestaurantCardView(restaurant: rest) {
                                        selectedRestaurant = rest
                                    }
                                }
                            }
                            .padding(.horizontal, AppMetrics.defaultPadding)
                            .padding(.top, 4)
                            .padding(.bottom, 90) // tab bar inset
                        }
                    }
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $selectedRestaurant) { restaurant in
                RestaurantDetailScreen(restaurant: restaurant)
            }
        }
    }
    
    // MARK: - Empty State
    private var emptyFilterStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundColor(AppColor.textMuted)
            Text(tr("no_places_found"))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(AppColor.textPrimary)
            Button(action: {
                withAnimation {
                    selectedCuisine = .all
                    searchText = ""
                }
            }) {
                Text(tr("reset_filters"))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(AppColor.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(AppColor.primaryLight)
                    .clipShape(Capsule())
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Filter Logic
    private var filteredRestaurants: [Restaurant] {
        var list = restaurants
        
        // 1. Filter by Cuisine (Food Type)
        if selectedCuisine != .all {
            list = list.filter { selectedCuisine.matches(restaurant: $0) }
        }
        
        // 2. Filter by Search Query
        if !searchText.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(searchText) ||
                $0.cuisineType.localizedCaseInsensitiveContains(searchText) ||
                $0.menuItems.contains { $0.name.localizedCaseInsensitiveContains(searchText) }
            }
        }
        
        return list
    }
}
