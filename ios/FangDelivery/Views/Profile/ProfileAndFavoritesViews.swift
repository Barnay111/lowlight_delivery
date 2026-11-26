import SwiftUI

// MARK: - Favorites Screen with Localization
struct FavoritesScreen: View {
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var selectedRestaurant: Restaurant? = nil
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background
                    .ignoresSafeArea()
                
                VStack(alignment: .leading, spacing: 16) {
                    Text(tr("tab_favorites"))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .padding(.horizontal, AppMetrics.defaultPadding)
                        .padding(.top, 8)
                    
                    if favoriteRestaurants.isEmpty {
                        VStack(spacing: 12) {
                            Spacer()
                            Image(systemName: "heart.slash")
                                .font(.system(size: 54))
                                .foregroundColor(AppColor.textMuted)
                            Text(tr("no_favorites"))
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(AppColor.textPrimary)
                            Text(tr("no_favorites_sub"))
                                .font(.system(size: 13))
                                .foregroundColor(AppColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 30)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 12) {
                                ForEach(favoriteRestaurants) { restaurant in
                                    RestaurantCardView(restaurant: restaurant) {
                                        selectedRestaurant = restaurant
                                    }
                                }
                            }
                            .padding(.horizontal, AppMetrics.defaultPadding)
                            .padding(.bottom, 90)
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
    
    private var favoriteRestaurants: [Restaurant] {
        MockData.restaurants.filter { favoritesManager.isFavorite(restaurantId: $0.id) }
    }
}

// MARK: - Profile Screen with Language Switcher
struct ProfileScreen: View {
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var apiClient = APIClient.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var serverAddress: String = "http://localhost:8081/api/v1"
    @State private var showBackendSettings: Bool = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background
                    .ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        // User Profile Header
                        HStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(AppColor.primaryLight)
                                    .frame(width: 70, height: 70)
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 64))
                                    .foregroundColor(AppColor.primary)
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Alex Johnson")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(AppColor.textPrimary)
                                
                                Text("+7 777 123 4567")
                                    .font(.system(size: 13))
                                    .foregroundColor(AppColor.textSecondary)
                                
                                Text("user@lowlight.kz")
                                    .font(.system(size: 13))
                                    .foregroundColor(AppColor.textSecondary)
                            }
                            
                            Spacer()
                        }
                        .padding()
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()
                        
                        // Language Selection Card (Dropdown Menu)
                        HStack(spacing: 12) {
                            Image(systemName: "globe")
                                .foregroundColor(AppColor.primary)
                                .font(.system(size: 18))
                                .frame(width: 24)
                            
                            Text(tr("app_language"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                            
                            Spacer()
                            
                            // Native Dropdown Menu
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
                                HStack(spacing: 8) {
                                    Text("\(localizationManager.currentLanguage.flag) \(localizationManager.currentLanguage.title)")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(AppColor.textPrimary)
                                    
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(AppColor.textSecondary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(AppColor.background)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                                )
                            }
                        }
                        .padding()
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()
                        
                        // Backend Connection Status Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Circle()
                                    .fill(apiClient.isConnectedToLiveBackend ? Color.green : Color.orange)
                                    .frame(width: 10, height: 10)
                                
                                Text(apiClient.isConnectedToLiveBackend ? tr("backend_connected") : tr("backend_offline"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(AppColor.textPrimary)
                                
                                Spacer()
                                
                                Button(action: { showBackendSettings.toggle() }) {
                                    Text(showBackendSettings ? "Hide" : "Settings")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(AppColor.primary)
                                }
                            }
                            
                            if showBackendSettings {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("REST API Endpoint (Spring Boot):")
                                        .font(.system(size: 12))
                                        .foregroundColor(AppColor.textSecondary)
                                    
                                    HStack {
                                        TextField("http://localhost:8081/api/v1", text: $serverAddress)
                                            .font(.system(size: 13))
                                            .textFieldStyle(RoundedBorderTextFieldStyle())
                                        
                                        Button("Save") {
                                            apiClient.setBaseURL(serverAddress)
                                        }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(AppColor.primary)
                                        .cornerRadius(8)
                                    }
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding()
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()
                        
                        // Settings Options Group
                        VStack(spacing: 2) {
                            profileOptionRow(icon: "mappin.circle.fill", title: tr("saved_addresses"), detail: locationManager.label)
                            profileOptionRow(icon: "creditcard.fill", title: tr("payment_methods"), detail: "")
                            profileOptionRow(icon: "bag.fill", title: tr("order_history"), detail: "")
                            profileOptionRow(icon: "bell.fill", title: tr("notifications"), detail: "")
                            profileOptionRow(icon: "questionmark.circle.fill", title: tr("help_support"), detail: "")
                        }
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()
                    }
                    .padding(.horizontal, AppMetrics.defaultPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 95)
                }
            }
            .navigationBarHidden(true)
        }
    }
    
    private func profileOptionRow(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(AppColor.primary)
                .frame(width: 24)
            
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(AppColor.textPrimary)
            
            Spacer()
            
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
            }
            
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(AppColor.textMuted)
        }
        .padding(14)
    }
}
