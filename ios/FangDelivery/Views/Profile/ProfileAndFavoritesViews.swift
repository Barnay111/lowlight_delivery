import SwiftUI

// MARK: - Profile Screen with Language Switcher
struct ProfileScreen: View {
    @State private var showAddressPicker = false
    @State private var showFavorites = false
    @State private var showProfileEditor = false
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var deleting = false
    @State private var deleteError: String?
    @Environment(\.openURL) private var openURL
    @ObservedObject var profileManager = UserProfileManager.shared
    @ObservedObject var cardsManager = SavedCardsManager.shared
    @ObservedObject var orderHistory = OrderHistoryManager.shared
    @ObservedObject var loyalty = LoyaltyManager.shared
    private var profile: UserProfile { profileManager.profile }
    @ObservedObject var favoritesManager = FavoritesManager.shared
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
                        // User Profile Header (tap to edit)
                        Button { showProfileEditor = true } label: {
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
                                    Text(profile.name.isEmpty ? tr("profile_fill_in") : profile.name)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(AppColor.textPrimary)
                                        .lineLimit(1)
                                    
                                    if profile.phone.isEmpty && profile.email.isEmpty {
                                        Text(tr("profile_tap_to_edit"))
                                            .font(.system(size: 13))
                                            .foregroundColor(AppColor.textSecondary)
                                    }
                                    if !profile.phone.isEmpty {
                                        Text(profile.phone)
                                            .font(.system(size: 13))
                                            .foregroundColor(AppColor.textSecondary)
                                    }
                                    if !profile.email.isEmpty {
                                        Text(profile.email)
                                            .font(.system(size: 13))
                                            .foregroundColor(AppColor.textSecondary)
                                            .lineLimit(1)
                                    }
                                }
                                
                                Spacer()
                                
                                Image(systemName: "pencil")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(AppColor.primary)
                                    .frame(width: 36, height: 36)
                                    .background(AppColor.primaryLight)
                                    .clipShape(Circle())
                            }
                            .padding()
                            .background(AppColor.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                            .cardShadow()
                        }
                        .buttonStyle(.plain)
                        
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
                            Button(action: { showAddressPicker = true }) {
                                profileOptionRow(icon: "mappin.circle.fill", title: tr("saved_addresses"), detail: locationManager.label)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            Button(action: { showFavorites = true }) {
                                profileOptionRow(
                                    icon: "heart.fill",
                                    title: tr("tab_favorites"),
                                    detail: favoritesManager.favoriteRestaurantIds.isEmpty ? "" : "\(favoritesManager.favoriteRestaurantIds.count)"
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            NavigationLink { PaymentMethodsScreen() } label: {
                                profileOptionRow(icon: "creditcard.fill", title: tr("payment_methods"), detail: cardsManager.selected.map { "•••• \($0.last4)" } ?? "")
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            NavigationLink { BonusesScreen() } label: {
                                profileOptionRow(icon: "gift.fill", title: tr("my_bonuses"), detail: loyalty.totalBalance > 0 ? formatTenge(loyalty.totalBalance) : "")
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            NavigationLink { OrderHistoryScreen() } label: {
                                profileOptionRow(icon: "bag.fill", title: tr("order_history"), detail: orderHistory.records.isEmpty ? "" : "\(orderHistory.records.count)")
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            NavigationLink { NotificationsSettingsScreen() } label: {
                                profileOptionRow(icon: "bell.fill", title: tr("notifications"), detail: "")
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                            NavigationLink { HelpSupportScreen() } label: {
                                profileOptionRow(icon: "questionmark.circle.fill", title: tr("help_support"), detail: "")
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()

                        // Legal documents
                        VStack(spacing: 2) {
                            ForEach(LegalDocs.Doc.allCases, id: \.self) { doc in
                                Button { openURL(LegalDocs.url(doc)) } label: {
                                    profileOptionRow(icon: doc.icon, title: tr(doc.titleKey), detail: "")
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .background(AppColor.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                        .cardShadow()

                        // Sign out
                        Button { showLogoutConfirm = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                    .font(.system(size: 16))
                                    .frame(width: 24)
                                Text(tr("logout"))
                                    .font(.system(size: 15, weight: .medium))
                                Spacer()
                            }
                            .foregroundColor(Color(hex: "#E53935"))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                            .background(AppColor.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                            .cardShadow()
                        }
                        .buttonStyle(.plain)
                        .confirmationDialog(tr("logout_confirm"), isPresented: $showLogoutConfirm, titleVisibility: .visible) {
                            Button(tr("logout"), role: .destructive) { AuthManager.shared.logout() }
                            Button(tr("cancel"), role: .cancel) {}
                        }

                        // Delete account (required by the App Store; RK Law 94-V right to withdraw consent)
                        Button { showDeleteConfirm = true } label: {
                            Group {
                                if deleting { ProgressView() }
                                else { Text(tr("delete_account")).font(.system(size: 14)).foregroundColor(AppColor.textSecondary) }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        .disabled(deleting)
                        .alert(tr("delete_account_confirm"), isPresented: $showDeleteConfirm) {
                            Button(tr("delete_account_action"), role: .destructive) {
                                deleting = true
                                Task {
                                    deleteError = await AuthManager.shared.deleteAccount()
                                    deleting = false
                                }
                            }
                            Button(tr("cancel"), role: .cancel) {}
                        } message: {
                            Text(tr("delete_account_text"))
                        }
                        if let deleteError {
                            Text(tr(deleteError))
                                .font(.system(size: 13))
                                .foregroundColor(Color(hex: "#E53935"))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, AppMetrics.defaultPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 95)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $showFavorites) {
                FavoritesScreen()
            }
            .sheet(isPresented: $showAddressPicker) {
                AddressPickerSheet()
            }
            .sheet(isPresented: $showProfileEditor) {
                ProfileEditView()
            }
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

// MARK: - Favorites Screen (opened from Profile)
struct FavoritesScreen: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var selectedRestaurant: Restaurant? = nil
    
    private var favoriteRestaurants: [Restaurant] {
        CatalogStore.shared.restaurants.filter { favoritesManager.isFavorite(restaurantId: $0.id) }
    }
    
    var body: some View {
        ZStack {
            AppColor.background
                .ignoresSafeArea()
            
            if favoriteRestaurants.isEmpty {
                VStack(spacing: 12) {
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
                }
                .padding(.bottom, 90)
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
                    .padding(.top, 8)
                    .padding(.bottom, 95)
                }
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                }
            }
            ToolbarItem(placement: .principal) {
                Text(tr("tab_favorites"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
            }
        }
        .navigationDestination(item: $selectedRestaurant) { restaurant in
            RestaurantDetailScreen(restaurant: restaurant)
        }
    }
}

// MARK: - Edit Profile
struct ProfileEditView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var name: String
    @State private var phone: String
    @State private var email: String

    init() {
        let p = UserProfileManager.shared.profile
        _name = State(initialValue: p.name)
        _phone = State(initialValue: p.phone.isEmpty ? "+7 " : p.phone)
        _email = State(initialValue: p.email)
    }

    private var phoneDigits: String { phone.filter(\.isNumber) }
    private var phoneValid: Bool { phoneDigits.count <= 1 || phoneDigits.count == 11 }
    private var emailValid: Bool {
        let e = email.trimmingCharacters(in: .whitespaces)
        return e.isEmpty || (e.contains("@") && e.split(separator: "@").last?.contains(".") == true)
    }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && phoneValid && emailValid
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(tr("profile_name")) {
                    TextField(tr("profile_name_placeholder"), text: $name)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                }
                Section {
                    TextField("+7 7__ ___ __ __", text: $phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                        .onChange(of: phone) { _, newValue in
                            let formatted = ProfileEditView.formatPhone(newValue)
                            if formatted != newValue { phone = formatted }
                        }
                } header: {
                    Text(tr("profile_phone"))
                } footer: {
                    if !phoneValid { Text(tr("profile_invalid_phone")).foregroundColor(AppColor.primary) }
                }
                Section {
                    TextField("", text: $email, prompt: Text(verbatim: "name@example.com").foregroundColor(AppColor.textMuted))
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text(tr("profile_email"))
                } footer: {
                    if !emailValid { Text(tr("profile_invalid_email")).foregroundColor(AppColor.primary) }
                }
            }
            .navigationTitle(tr("edit_profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("cancel")) { dismiss() }
                        .tint(AppColor.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("save")) {
                        UserProfileManager.shared.update(UserProfile(
                            name: name,
                            phone: phoneDigits.count == 11 ? phone : "",
                            email: email
                        ))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .tint(AppColor.primary)
                    .disabled(!canSave)
                }
            }
        }
    }

    /// "+7 777 123 45 67"
    static func formatPhone(_ input: String) -> String {
        var digits = input.filter(\.isNumber)
        if digits.first == "8" { digits.removeFirst(); digits = "7" + digits }
        if !digits.hasPrefix("7") { digits = "7" + digits }
        digits = String(digits.prefix(11))
        let rest = Array(digits.dropFirst())
        var out = "+7"
        for (i, d) in rest.enumerated() {
            if i == 0 || i == 3 || i == 6 || i == 8 { out += " " }
            out.append(d)
        }
        return rest.isEmpty ? "+7 " : out
    }
}
