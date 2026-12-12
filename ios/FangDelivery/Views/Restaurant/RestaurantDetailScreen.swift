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
    @ObservedObject var loyalty = LoyaltyManager.shared
    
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
    @State private var showBonusSheet = false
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
        .venueSwitchAlert(fromSheet: false)
        .sheet(isPresented: $showBonusSheet) {
            BonusProgramSheet(restaurant: restaurant)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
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
    
    // MARK: - Hero: full-bleed cover photo; the content card overlaps it
    private let heroHeight: CGFloat = 300
    private let cardOverlap: CGFloat = 28

    private var coverImageName: String {
        CatalogImage.exists(restaurant.bannerUrl) ? restaurant.bannerUrl
            : (restaurant.menuItems.first(where: { CatalogImage.exists($0.imageUrl) })?.imageUrl ?? "")
    }

    private var heroBanner: some View {
        // The image lives in an overlay so its natural (wider-than-screen) size from
        // .scaledToFill() can't widen the page: the frame is set by the screen, not the photo.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: heroHeight)
            .overlay {
                if CatalogImage.exists(coverImageName) {
                    CatalogImage(source: coverImageName)
                } else {
                    AppColor.bannerGradient
                }
            }
            .clipped()
            .overlay(
                LinearGradient(colors: [Color.black.opacity(0.35), Color.clear], startPoint: .top, endPoint: .center)
            )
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
    
    // MARK: - Content Card (rounded sheet over the cover, centered header)
    private var contentCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 8) {
                Text(restaurant.name)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                // ★ 4.6 (5.1k)   🛵 35 - 40 мин
                HStack(spacing: 18) {
                    if restaurant.reviewsCount > 0 {
                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .foregroundColor(AppColor.ratingGold)
                            Text("\(restaurant.formattedRating)  (\(restaurant.formattedReviewsCount))")
                        }
                    }
                    HStack(spacing: 5) {
                        Image(systemName: cartManager.orderType.iconName)
                            .foregroundColor(AppColor.primary)
                        Text(restaurant.timeDisplay(for: cartManager.orderType))
                    }
                }
                .font(.system(size: 14))
                .foregroundColor(AppColor.textSecondary)

                Text(restaurant.cuisineAndPriceDisplay)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)

                if !restaurant.isOpen {
                    Text(tr("closed_badge"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(hex: "#B45309"))
                } else if cartManager.orderType == .delivery && !restaurant.canDeliver {
                    Text(tr("pickup_only_hint"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Color(hex: "#B45309"))
                        .multilineTextAlignment(.center)
                } else if cartManager.orderType == .delivery {
                    HStack(spacing: 4) {
                        Text(tr("delivery_fee") + ":")
                        DeliveryFeeValue(state: restaurantQuoteState, font: .system(size: 14, weight: .medium))
                    }
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.textSecondary)
                    Label(tr("venue_courier_note"), systemImage: "bicycle")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                } else {
                    Text(restaurant.address)
                        .font(.system(size: 14))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .task(id: locationManager.selectedAddress + cartManager.orderType.rawValue) {
                if cartManager.orderType == .delivery && restaurant.canDeliver {
                    pricing.requestQuote(restaurantId: restaurant.id, address: locationManager.selectedAddress)
                }
            }
            
            // Venue bonus program card
            bonusCard
                .padding(.horizontal, 20)

            // Segment Tabs (Menu, Reviews, Info), evenly spread
            HStack(spacing: 0) {
                ForEach(detailTabs, id: \.id) { tab in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) { selectedTabIndex = tab.id }
                    }) {
                        VStack(spacing: 8) {
                            Text(tr(tab.titleKey))
                                .font(.system(size: 15, weight: selectedTabIndex == tab.id ? .semibold : .medium))
                                .foregroundColor(selectedTabIndex == tab.id ? AppColor.primary : AppColor.textPrimary)
                            Capsule()
                                .fill(selectedTabIndex == tab.id ? AppColor.primary : Color.clear)
                                .frame(width: 64, height: 2.5)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            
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
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: cardOverlap, topTrailingRadius: cardOverlap))
        .padding(.top, -cardOverlap)
    }

    // MARK: - Menu Sections (grouped by category)
    private var menuSections: [(id: String, title: String, items: [FoodMenuItem])] {
        let q = menuQuery.trimmingCharacters(in: .whitespaces)
        let matches: (FoodMenuItem) -> Bool = {
            q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.description.localizedCaseInsensitiveContains(q)
        }
        // Sections come from the backend (the venue's own menu categories), in the venue's order
        var order: [String] = []
        var grouped: [String: [FoodMenuItem]] = [:]
        for item in restaurant.menuItems where matches(item) {
            let key = item.sectionRu ?? "—"
            if grouped[key] == nil { order.append(key) }
            grouped[key, default: []].append(item)
        }
        return order.map { key in
            let items = grouped[key]!
            return ("sec_" + key, items.first?.section ?? tr("all_category"), items)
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
    
    private func addFromCard(_ item: FoodMenuItem) {
        let showToast = {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                lastAddedItemName = item.name
                showAddedToast = true
            }
        }
        // Another venue's dishes in the cart → the client is asked first, toast only once added
        if cartManager.addItem(item, restaurant: restaurant, onAdded: showToast) { showToast() }
    }

    /// Menu row: photo · name / price / rating · round orange "+", or "− N +" once in the cart
    private func dishRow(_ item: FoodMenuItem) -> some View {
        let inCart = cartManager.countFor(menuItemId: item.id)
        return HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(AppColor.searchBarBg)
                if CatalogImage.exists(item.imageUrl) {
                    CatalogImage(source: item.imageUrl)
                } else {
                    Image(systemName: "fork.knife")
                        .font(.system(size: 24))
                        .foregroundColor(AppColor.textMuted)
                }
            }
            .frame(width: 104, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 6) {
                Text(item.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(item.formattedPrice)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textPrimary)
                    if let old = item.formattedOriginalPrice {
                        Text(old)
                            .font(.system(size: 12))
                            .strikethrough()
                            .foregroundColor(AppColor.textMuted)
                    }
                }
                if !item.isNew {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.ratingGold)
                        Text(String(format: "%.1f", item.rating))
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if inCart > 0 {
                // "−  2  +" like in the cart
                HStack(spacing: 14) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { cartManager.decrementLast(menuItemId: item.id) }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 24, height: 24)
                    }
                    Text("\(inCart)")
                        .font(.system(size: 15))
                        .frame(minWidth: 14)
                    Button { cartManager.addItem(item, restaurant: restaurant) } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 24, height: 24)
                    }
                }
                .foregroundColor(AppColor.textPrimary)
                .buttonStyle(.plain)
            } else {
                Button { addFromCard(item) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(AppColor.primary)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { openedItem = item }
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
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .padding(.horizontal, 20)
                    
                    LazyVStack(spacing: 16) {
                        ForEach(section.items) { item in
                            dishRow(item)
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
    
    // MARK: - Info Tab (real data from the backend; empty fields are hidden)
    private var infoSection: some View {
        VStack(spacing: 12) {
            if !restaurant.address.isEmpty {
                infoCard(icon: "mappin.and.ellipse", color: AppColor.primary,
                         title: tr("restaurant_address_title"), text: restaurant.address,
                         actionIcon: "arrow.up.right.circle.fill") {
                    let q = "\(restaurant.address), \(restaurant.city)"
                        .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                    if let url = URL(string: "https://2gis.kz/search/\(q)") { UIApplication.shared.open(url) }
                }
            }
            if let hours = restaurant.workingHoursDisplay {
                infoCard(icon: "clock.fill", color: Color(hex: "#00BA88"),
                         title: tr("working_hours_title"), text: hours)
            }
            if let rules = restaurant.loyalty {
                infoCard(icon: "gift.fill", color: AppColor.primary,
                         title: tr("bonus_title"), text: Self.bonusRulesText(rules))
            }
            if let phone = restaurant.phone, !phone.isEmpty {
                infoCard(icon: "phone.fill", color: Color(hex: "#2F80ED"),
                         title: tr("contacts_title"), text: phone,
                         actionIcon: "phone.circle.fill") {
                    let digits = phone.filter { $0.isNumber || $0 == "+" }
                    if let url = URL(string: "tel:\(digits)") { UIApplication.shared.open(url) }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
    
    /// What the client gets here, visible at once: own bonuses, cashback rate, dish discounts
    @ViewBuilder
    private var bonusCard: some View {
        let balance = loyalty.balance(for: restaurant.id)
        let discount = restaurant.maxDiscountPercent
        if restaurant.loyalty != nil || balance > 0 || discount != nil {
            Button { showBonusSheet = true } label: {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        if restaurant.loyalty != nil || balance > 0 {
                            PerkTile(icon: "gift.fill", color: AppColor.primary,
                                     value: formatTenge(balance), label: tr("perk_my_bonuses"), highlighted: true)
                        }
                        if let rules = restaurant.loyalty, rules.accrualPercent > 0 {
                            PerkTile(icon: "arrow.uturn.backward.circle.fill", color: AppColor.discountGreen,
                                     value: Self.percent(rules.accrualPercent), label: tr("perk_cashback"))
                        }
                        if let discount {
                            PerkTile(icon: "percent", color: Color(hex: "#E53935"),
                                     value: "−\(discount)%", label: tr("perk_discounts"))
                        }
                    }
                    if let rules = restaurant.loyalty {
                        HStack(spacing: 4) {
                            Text(String(format: tr("perk_pay_hint"), Self.percent(rules.maxRedeemPercent)))
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    static func percent(_ value: Double) -> String {
        value.rounded() == value ? "\(Int(value))%" : String(format: "%.1f%%", value)
    }

    static func bonusRulesText(_ rules: VenueLoyalty) -> String {
        String(format: tr("bonus_rules"), percent(rules.accrualPercent), percent(rules.maxRedeemPercent),
               rules.inactivityExpiryDays)
    }

    private func infoCard(icon: String, color: Color, title: String, text: String,
                          actionIcon: String? = nil, action: (() -> Void)? = nil) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                Text(text)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let actionIcon, let action {
                Button(action: action) {
                    Image(systemName: actionIcon)
                        .font(.system(size: 24))
                        .foregroundColor(color)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(hex: "#F9FAFB"))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.black.opacity(0.05), lineWidth: 1))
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

// MARK: - Bonus program sheet ("how it works")
struct BonusProgramSheet: View {
    let restaurant: Restaurant
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var loyalty = LoyaltyManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared

    var body: some View {
        let balance = loyalty.balance(for: restaurant.id)
        let pending = loyalty.pending(for: restaurant.id)
        ScrollView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 10) {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 68, height: 68)
                        .background(LinearGradient(colors: [AppColor.primary, Color(hex: "#FF8A3D")],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: AppColor.primary.opacity(0.3), radius: 10, x: 0, y: 5)
                    Text(tr("bonus_sheet_title"))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                    Text(restaurant.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                }
                .padding(.top, 24)

                // Balance
                VStack(spacing: 4) {
                    Text(tr("bonus_balance"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                    Text(formatTenge(balance))
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundColor(AppColor.primary)
                    if pending > 0 {
                        Text(String(format: tr("bonus_pending"), formatTenge(pending)))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppColor.discountGreen)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(AppColor.primaryLight)
                .clipShape(RoundedRectangle(cornerRadius: 18))

                // How it works
                if let rules = restaurant.loyalty {
                    VStack(alignment: .leading, spacing: 16) {
                        step("bag.fill", String(format: tr("bonus_step_earn"), RestaurantDetailScreen.percent(rules.accrualPercent)))
                        step("creditcard.fill", String(format: tr("bonus_step_spend"), RestaurantDetailScreen.percent(rules.maxRedeemPercent)))
                        step("clock.fill", String(format: tr("bonus_step_expire"), rules.inactivityExpiryDays))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(tr("bonus_paused"))
                        .font(.system(size: 14))
                        .foregroundColor(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                }

                Text(tr("bonus_rate"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)

                Button { dismiss() } label: {
                    Text(tr("bonus_got_it"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(AppColor.primary)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(AppColor.cardBackground)
    }

    private func step(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(AppColor.primary)
                .frame(width: 38, height: 38)
                .background(AppColor.primaryLight)
                .clipShape(Circle())
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 9)
        }
    }
}
