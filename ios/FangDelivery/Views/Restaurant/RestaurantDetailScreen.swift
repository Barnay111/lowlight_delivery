import SwiftUI

// MARK: - Restaurant Detail Screen with Multilingual Support (matching Screenshot 3)
struct RestaurantDetailScreen: View {
    let restaurant: Restaurant
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var pricing = DeliveryPricingService.shared
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    @State private var selectedTabIndex: Int = 0
    @State private var activeCategoryId: String? = nil
    @State private var isProgrammaticScroll = false
    @State private var inlineChipsMinY: CGFloat = .greatestFiniteMagnitude
    @State private var sectionOffsets: [String: CGFloat] = [:]
    @State private var safeTop: CGFloat = 59
    @State private var viewportHeight: CGFloat = 852
    @State private var scrollProxy: ScrollViewProxy? = nil
    
    private let compactBarHeight: CGFloat = 52
    private let chipsBarHeight: CGFloat = 52
    /// Bottom edge of the compact nav bar (screen coordinates)
    private var compactBarBottom: CGFloat { safeTop + compactBarHeight }
    /// Bottom edge of the sticky nav + chips block (screen coordinates)
    private var stickyBottom: CGFloat { compactBarBottom + chipsBarHeight }
    /// Sticky header shows once the inline chips row reaches the compact bar
    private var showStickyHeader: Bool { selectedTabIndex == 0 && inlineChipsMinY <= compactBarBottom }
    @State private var showAddedToast: Bool = false
    @State private var lastAddedItemName: String = ""
    @State private var openedItem: FoodMenuItem? = nil
    @State private var isSearchingMenu = false
    @State private var menuQuery = ""
    @FocusState private var menuSearchFocused: Bool
    
    private var detailTabs: [(id: Int, titleKey: String)] {
        [
            (0, "menu"),
            (1, "reviews"),
            (2, "info")
        ]
    }
    
    var body: some View {
        GeometryReader { root in
            ScrollViewReader { proxy in
                ZStack(alignment: .top) {
                    AppColor.background
                        .ignoresSafeArea()
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            // Top Hero Banner with Official Storefront Logo (matching Screenshot 3)
                            heroBanner
                            
                            contentCard
                        }
                        .padding(.bottom, 100)
                    }
                    .coordinateSpace(name: "detailScroll")
                    .ignoresSafeArea(edges: .top)
                    .onPreferenceChange(InlineChipsMinYKey.self) { inlineChipsMinY = $0 }
                    .onPreferenceChange(MenuSectionOffsetsKey.self) { offsets in
                        sectionOffsets = offsets
                        updateActiveCategoryFromScroll()
                    }
                    
                    if showStickyHeader {
                        stickyHeader
                            .transition(.opacity)
                    } else {
                        // Top Navigation Floating Buttons (< and Heart)
                        topFloatingNavButtons
                            .ignoresSafeArea(edges: .top)
                    }

                }
                .animation(.easeInOut(duration: 0.18), value: showStickyHeader)
                .onAppear {
                    scrollProxy = proxy
                    safeTop = root.safeAreaInsets.top
                    viewportHeight = root.size.height + root.safeAreaInsets.top
                    if activeCategoryId == nil { activeCategoryId = menuSections.first?.id }
                }
                .onChange(of: root.size) { _, _ in
                    safeTop = root.safeAreaInsets.top
                    viewportHeight = root.size.height + root.safeAreaInsets.top
                }
            }
        }
        .navigationBarHidden(true)
        .overlay(
            toastOverlay
        )
        .sheet(item: $openedItem) { item in
            DishDetailSheet(item: item, restaurant: restaurant) { added, qty in
                lastAddedItemName = qty > 1 ? "\(added.name) × \(qty)" : added.name
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { showAddedToast = true }
            }
            .presentationDragIndicator(.hidden)
        }
    }
    
    // MARK: - Sticky Header (compact nav + category chips, Glovo-style)
    private var stickyHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                        .frame(width: 36, height: 36)
                }
                
                Text(restaurant.name)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                
                Button(action: {
                    favoritesManager.toggleFavorite(restaurantId: restaurant.id)
                }) {
                    Image(systemName: favoritesManager.isFavorite(restaurantId: restaurant.id) ? "heart.fill" : "heart")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(favoritesManager.isFavorite(restaurantId: restaurant.id) ? AppColor.primary : AppColor.textPrimary)
                        .frame(width: 36, height: 36)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: compactBarHeight)
            
            categoryChipsRow
                .frame(height: chipsBarHeight)
            
            Divider()
                .background(AppColor.divider)
        }
        .padding(.top, safeTop)
        .background(
            AppColor.cardBackground
                .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 3)
        )
        .ignoresSafeArea(edges: .top)
    }
    
    // MARK: - Hero: cover photo with a curved bottom + logo tile
    private let heroHeight: CGFloat = 250

    private var coverImageName: String {
        UIImage(named: restaurant.bannerUrl) != nil ? restaurant.bannerUrl
            : (restaurant.menuItems.first(where: { UIImage(named: $0.imageUrl) != nil })?.imageUrl ?? "")
    }

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            // The image lives in an overlay so its natural (wider-than-screen) size from
            // .scaledToFill() can't widen the page: the frame is set by the screen, not the photo.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: heroHeight)
                .overlay {
                    if UIImage(named: coverImageName) != nil {
                        Image(coverImageName)
                            .resizable()
                            .scaledToFill()
                    } else {
                        AppColor.bannerGradient
                    }
                }
                .clipped()
            .overlay(
                LinearGradient(colors: [Color.black.opacity(0.35), Color.clear], startPoint: .top, endPoint: .center)
            )
            .clipShape(CurvedBottomShape(curve: 22))

            // Logo tile overlapping the cover
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.white)
                if UIImage(named: restaurant.imageUrl) != nil {
                    Image(restaurant.imageUrl)
                        .resizable()
                        .scaledToFit()
                        .padding(10)
                } else {
                    Image(systemName: "fork.knife")
                        .font(.system(size: 30))
                        .foregroundColor(AppColor.primary)
                }
            }
            .frame(width: 84, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
            .padding(.leading, 20)
            .offset(y: 34)
        }
        .padding(.bottom, 34)
    }

    // MARK: - Top Floating Buttons (back · search · favorite · share)
    private func roundButton(_ icon: String, tint: Color = AppColor.textPrimary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 44, height: 44)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
        }
    }

    private var topFloatingNavButtons: some View {
        HStack(spacing: 10) {
            roundButton("chevron.left") { dismiss() }
            Spacer()
            roundButton("magnifyingglass") { startMenuSearch() }
            roundButton(
                favoritesManager.isFavorite(restaurantId: restaurant.id) ? "heart.fill" : "heart",
                tint: favoritesManager.isFavorite(restaurantId: restaurant.id) ? AppColor.primary : AppColor.textPrimary
            ) {
                favoritesManager.toggleFavorite(restaurantId: restaurant.id)
            }
            ShareLink(item: "\(restaurant.name) — \(restaurant.address)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 56)
    }

    private func startMenuSearch() {
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedTabIndex = 0
            isSearchingMenu = true
        }
        withAnimation(.easeInOut(duration: 0.35)) {
            scrollProxy?.scrollTo("menu_top", anchor: .top)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { menuSearchFocused = true }
    }

    private var restaurantQuoteState: DeliveryQuoteState? {
        pricing.state(restaurantId: restaurant.id, address: locationManager.selectedAddress)
    }
    
    // MARK: - Content Card
    private var contentCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Restaurant title
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    Text(restaurant.name)
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundColor(AppColor.textPrimary)
                        .lineLimit(2)
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { selectedTabIndex = 2 }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(AppColor.searchBarBg)
                            .clipShape(Circle())
                    }
                }

                // Delivery / Pickup as two outlined boxes
                HStack(spacing: 12) {
                    ForEach(OrderType.allCases) { type in
                        let isOn = cartManager.orderType == type
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { cartManager.orderType = type }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: type.iconName)
                                    .font(.system(size: 17, weight: .semibold))
                                Text(type.title)
                                    .font(.system(size: 16, weight: .semibold))
                                Spacer(minLength: 0)
                            }
                            .foregroundColor(isOn ? AppColor.textPrimary : AppColor.textSecondary)
                            .padding(.horizontal, 16)
                            .frame(height: 54)
                            .background(isOn ? AppColor.primaryLight : Color.white)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(isOn ? AppColor.primary : AppColor.divider, lineWidth: isOn ? 2 : 1.5)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Rating · time · delivery fee
                HStack(alignment: .top, spacing: 0) {
                    infoStat(icon: "hand.thumbsup.fill", tint: Color(hex: "#10B981"), title: "\(Int((restaurant.rating / 5 * 100).rounded()))% (\(restaurant.formattedReviewsCount))") {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { selectedTabIndex = 1 }
                        } label: {
                            Text(tr("reviews_link"))
                                .font(.system(size: 14, weight: .bold))
                                .underline()
                                .foregroundColor(AppColor.primary)
                        }
                    }
                    infoStat(icon: "clock.fill", tint: AppColor.ratingGold, title: restaurant.timeDisplay(for: cartManager.orderType)) {
                        Text(cartManager.orderType == .delivery ? tr("delivery_time_label") : tr("ready_in"))
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                    }
                    if cartManager.orderType == .delivery {
                        infoStat(icon: "bicycle", tint: AppColor.primary, title: nil) {
                            VStack(spacing: 2) {
                                DeliveryFeeValue(state: restaurantQuoteState, font: .system(size: 14, weight: .semibold))
                                if case .ready(let quote) = restaurantQuoteState, let distance = quote.distanceDisplay {
                                    Text(distance)
                                        .font(.system(size: 12))
                                        .foregroundColor(AppColor.textSecondary)
                                }
                            }
                        }
                    } else {
                        infoStat(icon: "mappin.and.ellipse", tint: AppColor.primary, title: nil) {
                            Text(restaurant.address)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(AppColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                }
                .task(id: locationManager.selectedAddress + cartManager.orderType.rawValue) {
                    if cartManager.orderType == .delivery {
                        pricing.requestQuote(restaurantId: restaurant.id, address: locationManager.selectedAddress)
                    }
                }

                // Open / closed status
                HStack(spacing: 8) {
                    Text(restaurant.isOpen ? tr("now_open_badge") : tr("closed_badge"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(restaurant.isOpen ? AppColor.discountGreen : Color(hex: "#8B6914"))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Text("· " + restaurant.cuisineAndPriceDisplay)
                        .font(.system(size: 15))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            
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
    }

    private func infoStat<Footer: View>(icon: String, tint: Color, title: String?, @ViewBuilder footer: () -> Footer) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 46, height: 46)
                .background(tint.opacity(0.14))
                .clipShape(Circle())
            if let title {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            footer()
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Menu Sections (grouped by category)
    private var menuSections: [(id: String, title: String, items: [FoodMenuItem])] {
        let q = menuQuery.trimmingCharacters(in: .whitespaces)
        return MockData.categories.compactMap { cat in
            let items = restaurant.menuItems.filter {
                $0.categoryId == cat.id && (q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.description.localizedCaseInsensitiveContains(q))
            }
            return items.isEmpty ? nil : (cat.id, cat.name, items)
        }
    }
    
    /// Highlights the section whose header has passed under the sticky header
    private func updateActiveCategoryFromScroll() {
        guard !isProgrammaticScroll else { return }
        let threshold = stickyBottom + 12
        var current = menuSections.first?.id
        for section in menuSections {
            if let y = sectionOffsets[section.id], y <= threshold {
                current = section.id
            }
        }
        if current != activeCategoryId {
            withAnimation(.easeInOut(duration: 0.2)) {
                activeCategoryId = current
            }
        }
    }
    
    private func scrollToSection(_ id: String) {
        isProgrammaticScroll = true
        withAnimation(.easeInOut(duration: 0.2)) {
            activeCategoryId = id
        }
        // Zero-height marker is aligned right under the sticky header
        let anchorY = min(0.9, stickyBottom / max(viewportHeight, 1))
        withAnimation(.easeInOut(duration: 0.4)) {
            scrollProxy?.scrollTo("section_\(id)", anchor: UnitPoint(x: 0.5, y: anchorY))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isProgrammaticScroll = false
        }
    }
    
    private var categoryChipsRow: some View {
        ScrollViewReader { chipsProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(menuSections, id: \.id) { section in
                        let isSelected = activeCategoryId == section.id
                        Button(action: { scrollToSection(section.id) }) {
                            Text(section.title)
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(isSelected ? AppColor.primary : Color(hex: "#F2F3F5"))
                                .foregroundColor(isSelected ? .white : AppColor.textPrimary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .id("chip_\(section.id)")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .onChange(of: activeCategoryId) { _, newValue in
                guard let newValue else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    chipsProxy.scrollTo("chip_\(newValue)", anchor: .center)
                }
            }
        }
    }
    
    // MARK: - Recommendations (popular dishes carousel)
    private var recommendedItems: [FoodMenuItem] {
        let popular = restaurant.menuItems.filter(\.isPopular)
        let list = popular.count >= 3 ? popular : restaurant.menuItems.sorted { $0.rating > $1.rating }
        return Array(list.prefix(10))
    }

    private func addFromCard(_ item: FoodMenuItem) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            cartManager.addItem(item, restaurant: restaurant)
            lastAddedItemName = item.name
            showAddedToast = true
        }
    }

    private func dishCard(_ item: FoodMenuItem) -> some View {
        DishCard(
            item: item,
            inCartCount: cartManager.countFor(menuItemId: item.id),
            onOpen: { openedItem = item },
            onAdd: { addFromCard(item) }
        )
    }

    private var recommendationsBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("recommended_for_you"))
                .font(.system(size: 24, weight: .heavy))
                .foregroundColor(AppColor.textPrimary)
                .padding(.horizontal, 20)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(recommendedItems) { item in
                        dishCard(item).frame(width: 150)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.top, 8)
    }

    private var menuSearchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(AppColor.textSecondary)
            TextField(tr("search_menu_placeholder"), text: $menuQuery)
                .font(.system(size: 15))
                .focused($menuSearchFocused)
                .autocorrectionDisabled()
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    menuQuery = ""
                    isSearchingMenu = false
                    menuSearchFocused = false
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(AppColor.textMuted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(AppColor.searchBarBg)
        .clipShape(Capsule())
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    // MARK: - Menu Items List (all categories, one scroll)
    private var menuItemsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0).id("menu_top")

            if isSearchingMenu {
                menuSearchField
            } else if !recommendedItems.isEmpty {
                recommendationsBlock
                    .padding(.bottom, 12)
            }

            categoryChipsRow
                .padding(.top, 4)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: InlineChipsMinYKey.self,
                            value: geo.frame(in: .named("detailScroll")).minY
                        )
                    }
                )

            if menuSections.isEmpty {
                Text(tr("nothing_found_menu"))
                    .font(.system(size: 15))
                    .foregroundColor(AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            }
            
            ForEach(menuSections, id: \.id) { section in
                VStack(alignment: .leading, spacing: 14) {
                    Color.clear
                        .frame(height: 0)
                        .id("section_\(section.id)")
                    
                    Text(section.title)
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(AppColor.textPrimary)
                        .padding(.horizontal, 20)
                    
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                        alignment: .leading,
                        spacing: 20
                    ) {
                        ForEach(section.items) { item in
                            dishCard(item)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.top, 18)
                .padding(.bottom, 8)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: MenuSectionOffsetsKey.self,
                            value: [section.id: geo.frame(in: .named("detailScroll")).minY]
                        )
                    }
                )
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

// MARK: - Cover shape with a soft curved bottom edge
private struct CurvedBottomShape: Shape {
    var curve: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: rect.maxX, y: 0))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - curve))
        p.addQuadCurve(to: CGPoint(x: 0, y: rect.maxY - curve),
                       control: CGPoint(x: rect.midX, y: rect.maxY + curve))
        p.closeSubpath()
        return p
    }
}

// MARK: - Scroll tracking preference keys
private struct InlineChipsMinYKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = min(value, nextValue())
    }
}

private struct MenuSectionOffsetsKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}
