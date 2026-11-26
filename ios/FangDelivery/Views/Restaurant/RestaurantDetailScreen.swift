import SwiftUI

// MARK: - Restaurant Detail Screen with Multilingual Support (matching Screenshot 3)
struct RestaurantDetailScreen: View {
    let restaurant: Restaurant
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    @State private var selectedTabIndex: Int = 0
    @State private var selectedFoodCategoryId: String? = nil
    @State private var showAddedToast: Bool = false
    @State private var lastAddedItemName: String = ""
    
    private var detailTabs: [(id: Int, titleKey: String)] {
        [
            (0, "menu"),
            (1, "reviews"),
            (2, "info")
        ]
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            AppColor.background
                .ignoresSafeArea()
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    // Top Hero Banner with Official Storefront Logo (matching Screenshot 3)
                    heroBanner
                    
                    // Main Overlapping Content Card
                    contentCard
                        .offset(y: -24)
                }
                .padding(.bottom, 170)
            }
            .ignoresSafeArea(edges: .top)
            
            // Top Navigation Floating Buttons (< and Heart)
            topFloatingNavButtons
                .ignoresSafeArea(edges: .top)
            
            // Floating View Cart Bar if Cart has items
            if !cartManager.items.isEmpty {
                VStack {
                    Spacer()
                    floatingCartButton
                }
                .padding(.bottom, 102)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarHidden(true)
        .overlay(
            toastOverlay
        )
    }
    
    // MARK: - Hero Banner (matching Screenshot 3)
    private var heroBanner: some View {
        ZStack(alignment: .center) {
            LinearGradient(
                colors: [Color(hex: "#1A1715"), Color(hex: "#0D0C0B")],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 290)
            
            // Ambient warm glow behind logo
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#FF6600").opacity(0.25), Color.clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: 130
                    )
                )
                .frame(width: 260, height: 260)
                .offset(y: -15)
            
            // Official Illuminated Logo Sign (matching Screenshot 3)
            ZStack {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(hex: "#141312"))
                    .frame(width: 130, height: 130)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.5), radius: 15, x: 0, y: 8)
                
                if UIImage(named: restaurant.imageUrl) != nil {
                    Image(restaurant.imageUrl)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100, height: 100)
                        .shadow(color: Color(hex: "#FF5A1F").opacity(0.3), radius: 8)
                } else {
                    Text("🍔")
                        .font(.system(size: 60))
                }
            }
            .offset(y: -15)
        }
        .frame(height: 290)
    }
    
    // MARK: - Top Floating Buttons
    private var topFloatingNavButtons: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
            }
            
            Spacer()
            
            Button(action: {
                favoritesManager.toggleFavorite(restaurantId: restaurant.id)
            }) {
                Image(systemName: favoritesManager.isFavorite(restaurantId: restaurant.id) ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(favoritesManager.isFavorite(restaurantId: restaurant.id) ? AppColor.primary : AppColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 56)
    }
    
    // MARK: - Content Card
    private var contentCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Restaurant Title & Rating
            VStack(alignment: .leading, spacing: 8) {
                Text(restaurant.name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.ratingGold)
                        
                        Text("\(restaurant.formattedRating) (\(restaurant.formattedReviewsCount))")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(AppColor.textPrimary)
                    }
                    
                    Text("•")
                        .foregroundColor(AppColor.textMuted)
                    
                    HStack(spacing: 4) {
                        Text("🔥")
                            .font(.system(size: 12))
                        Text(restaurant.deliveryTimeDisplay)
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
                
                Text(restaurant.cuisineAndPriceDisplay)
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                
                Text(tr("free_delivery_above"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            
            // Segment Tabs (Menu, Reviews, Info)
            VStack(spacing: 0) {
                HStack(spacing: 40) {
                    ForEach(detailTabs, id: \.id) { tab in
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedTabIndex = tab.id
                            }
                        }) {
                            VStack(spacing: 8) {
                                Text(tr(tab.titleKey))
                                    .font(.system(size: 15, weight: selectedTabIndex == tab.id ? .bold : .medium))
                                    .foregroundColor(selectedTabIndex == tab.id ? AppColor.primary : AppColor.textSecondary)
                                
                                Rectangle()
                                    .fill(selectedTabIndex == tab.id ? AppColor.primary : Color.clear)
                                    .frame(height: 2.5)
                                    .cornerRadius(1.5)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                
                Divider()
                    .background(AppColor.divider)
            }
            
            // Tab Content
            if selectedTabIndex == 0 {
                menuItemsList
            } else if selectedTabIndex == 1 {
                reviewsList
            } else {
                infoSection
            }
        }
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 28))
    }
    
    // MARK: - Category Filter Chips for Menu
    private var restaurantCategories: [(id: String, title: String, emoji: String)] {
        var list: [(id: String, title: String, emoji: String)] = [
            ("all", tr("all_category"), "⭐️")
        ]
        let itemCategoryIds = Set(restaurant.menuItems.map { $0.categoryId })
        for cat in MockData.categories {
            if itemCategoryIds.contains(cat.id) {
                list.append((cat.id, cat.name, cat.iconEmoji))
            }
        }
        return list
    }
    
    private var categoryFilterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(restaurantCategories, id: \.id) { cat in
                    let isSelected = (selectedFoodCategoryId == cat.id) || (selectedFoodCategoryId == nil && cat.id == "all")
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedFoodCategoryId = cat.id == "all" ? nil : cat.id
                        }
                    }) {
                        HStack(spacing: 6) {
                            Text(cat.emoji)
                                .font(.system(size: 13))
                            Text(cat.title)
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(isSelected ? AppColor.primary : Color(hex: "#F2F3F5"))
                        .foregroundColor(isSelected ? .white : AppColor.textPrimary)
                        .clipShape(Capsule())
                        .shadow(color: isSelected ? AppColor.primary.opacity(0.35) : Color.clear, radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
    }
    
    private var filteredMenuItems: [FoodMenuItem] {
        if let catId = selectedFoodCategoryId, catId != "all" {
            return restaurant.menuItems.filter { $0.categoryId == catId }
        }
        return restaurant.menuItems
    }
    
    // MARK: - Menu Items List (Screenshot 3 + Category Filters)
    private var menuItemsList: some View {
        VStack(spacing: 12) {
            categoryFilterChips
            
            if filteredMenuItems.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "fork.knife.circle")
                        .font(.system(size: 40))
                        .foregroundColor(AppColor.textSecondary.opacity(0.4))
                        .padding(.top, 20)
                    Text(tr("no_dishes_in_category"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            } else {
                VStack(spacing: 16) {
                    ForEach(filteredMenuItems) { item in
                        HStack(spacing: 14) {
                            // Dish Image from Unsplash
                            FoodVisualView(type: item.imageUrl, size: 76)
                            
                            // Details
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.name)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(AppColor.textPrimary)
                                    .lineLimit(1)
                                
                                Text(item.formattedPrice)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(AppColor.primary)
                                
                                HStack(spacing: 4) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(AppColor.ratingGold)
                                    
                                    Text(String(format: "%.1f", item.rating))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(AppColor.textSecondary)
                                }
                            }
                            
                            Spacer()
                            
                            // Orange "+" Button
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    cartManager.addItem(item, restaurant: restaurant)
                                    lastAddedItemName = item.name
                                    showAddedToast = true
                                }
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(AppColor.primary)
                                        .frame(width: 36, height: 36)
                                        .shadow(color: AppColor.primary.opacity(0.35), radius: 6, x: 0, y: 3)
                                    
                                    Image(systemName: "plus")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }
    
    // MARK: - Reviews Tab
    private var reviewsList: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(0..<3) { i in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(["Alex Johnson", "Зарина С.", "Дәурен М."][i])
                            .font(.system(size: 14, weight: .semibold))
                        Spacer()
                        HStack(spacing: 2) {
                            ForEach(0..<5) { _ in
                                Image(systemName: "star.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(AppColor.ratingGold)
                            }
                        }
                    }
                    Text([
                        localizationManager.currentLanguage == .kk ? "Классикалық бургер өте шырынды, ыстық және дәмді болды! Жеткізу өте жылдам." : "Бургер был свежий, горячий и очень сочный! Доставка быстрая.",
                        localizationManager.currentLanguage == .kk ? "Қаладағы ең жақсы фри картобы. Барлығына кеңес беремін." : "Лучшая картошка фри и напитки. 10 из 10.",
                        localizationManager.currentLanguage == .kk ? "Әрқашан уақытында және таза оралған." : "Всегда надежно. Привезли теплым и аккуратно упакованным."
                    ][i])
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                }
                .padding()
                .background(AppColor.background)
                .cornerRadius(12)
            }
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Info Tab (Enriched Cards)
    private var infoSection: some View {
        VStack(spacing: 14) {
            // 1. Address Card
            infoCard(
                iconName: "mappin.and.ellipse",
                iconColor: AppColor.primary,
                categoryTitle: tr("restaurant_address_title"),
                mainText: restaurant.address,
                subText: tr("restaurant_address_subtitle"),
                actionIcon: "arrow.up.right.circle.fill",
                badgeText: "3.2 км"
            )
            
            // 2. Working Hours Card
            infoCard(
                iconName: "clock.fill",
                iconColor: Color(hex: "#00BA88"),
                categoryTitle: tr("working_hours_title"),
                mainText: localizationManager.currentLanguage == .kk ? "Күн сайын: 10:00 – 23:30" : "Ежедневно: 10:00 – 23:30",
                subText: tr("working_hours_subtitle"),
                actionIcon: nil,
                badgeText: tr("now_open_badge")
            )
            
            // 3. Contacts & Phone Card
            infoCard(
                iconName: "phone.fill",
                iconColor: Color(hex: "#2F80ED"),
                categoryTitle: tr("contacts_title"),
                mainText: "+7 (727) 355-12-12",
                subText: tr("contacts_subtitle"),
                actionIcon: "phone.circle.fill",
                badgeText: tr("support_badge")
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
    
    private func infoCard(
        iconName: String,
        iconColor: Color,
        categoryTitle: String,
        mainText: String,
        subText: String,
        actionIcon: String? = nil,
        badgeText: String? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(iconColor.opacity(0.12))
                        .frame(width: 46, height: 46)
                    
                    Image(systemName: iconName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(iconColor)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(categoryTitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                    
                    Text(mainText)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
                
                if let badge = badgeText {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(iconColor.opacity(0.12))
                        .foregroundColor(iconColor)
                        .clipShape(Capsule())
                }
            }
            
            Divider()
                .opacity(0.6)
            
            HStack(spacing: 8) {
                Text(subText)
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                    .lineLimit(2)
                
                Spacer()
                
                if let action = actionIcon {
                    Image(systemName: action)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(iconColor)
                }
            }
        }
        .padding(16)
        .background(Color(hex: "#F9FAFB"))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }
    
    private var cartSummaryText: String {
        let count = cartManager.totalItemCount
        switch localizationManager.currentLanguage {
        case .ru:
            let mod10 = count % 10
            let mod100 = count % 100
            let word: String
            if mod10 == 1 && mod100 != 11 {
                word = "позиция"
            } else if mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20) {
                word = "позиции"
            } else {
                word = "позиций"
            }
            return "\(count) \(word) в корзине"
        case .kk:
            return "Себетте \(count) тауар"
        case .en:
            return "\(count) \(count == 1 ? "item" : "items") in cart"
        }
    }
    
    // MARK: - Floating Cart Bar
    private var floatingCartButton: some View {
        Button(action: {
            NotificationCenter.default.post(name: NSNotification.Name("SwitchToCartTab"), object: nil)
            dismiss()
        }) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(cartSummaryText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                    Text(formatTenge(cartManager.total))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Spacer()
                
                HStack(spacing: 6) {
                    Text(tr("view_cart"))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(AppColor.primary)
                    .shadow(color: Color.black.opacity(0.25), radius: 10, x: 0, y: 4)
            )
            .padding(.horizontal, 16)
        }
    }
    
    // MARK: - Toast
    private var toastOverlay: some View {
        Group {
            if showAddedToast {
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.white)
                        Text("\(tr("added_to_cart")): \(lastAddedItemName)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.85))
                    .clipShape(Capsule())
                    .padding(.top, 50)
                    Spacer()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                        withAnimation { showAddedToast = false }
                    }
                }
            }
        }
    }
}
