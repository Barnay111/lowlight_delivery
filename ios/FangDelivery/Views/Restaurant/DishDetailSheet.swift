import SwiftUI

// MARK: - Dish image tile (light background, used in cards and the dish sheet)
struct DishImageTile: View {
    let imageName: String
    var cornerRadius: CGFloat = 18

    var body: some View {
        Color(hex: "#F2F3F5")
            .overlay {
                if UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "fork.knife")
                        .font(.system(size: 28))
                        .foregroundColor(AppColor.textMuted)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

// MARK: - Dish card (image with "+" button, name, price)
struct DishCard: View {
    let item: FoodMenuItem
    let inCartCount: Int
    var onOpen: () -> Void
    var onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                DishImageTile(imageName: item.imageUrl)
                    .aspectRatio(1, contentMode: .fit)
                    .onTapGesture(perform: onOpen)

                Button(action: onAdd) {
                    ZStack {
                        Circle()
                            .fill(inCartCount > 0 ? AppColor.primary : Color.white)
                            .frame(width: 38, height: 38)
                            .shadow(color: Color.black.opacity(0.15), radius: 4, x: 0, y: 2)
                        if inCartCount > 0 {
                            Text("\(inCartCount)")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(item.formattedPrice)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                    if let old = item.originalPrice, old > item.price {
                        Text(formatTenge(old))
                            .font(.system(size: 12))
                            .strikethrough()
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
        }
    }
}

// MARK: - Dish detail sheet (opens on tap)
struct DishDetailSheet: View {
    let item: FoodMenuItem
    let restaurant: Restaurant
    var onAdded: (FoodMenuItem, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var quantity = 1
    @State private var titleMaxY: CGFloat = .greatestFiniteMagnitude
    @State private var showFullImage = false
    @State private var shownItem: FoodMenuItem
    /// groupId → chosen option ids
    @State private var selection: [String: Set<String>] = [:]
    @State private var highlightedGroup: String? = nil

    init(item: FoodMenuItem, restaurant: Restaurant, onAdded: @escaping (FoodMenuItem, Int) -> Void) {
        self.item = item
        self.restaurant = restaurant
        self.onAdded = onAdded
        _shownItem = State(initialValue: item)
    }

    /// Compact title appears once the big title scrolls under the close button
    private var showCompactTitle: Bool { titleMaxY < 70 }

    private var alsoOrdered: [FoodMenuItem] {
        let others = restaurant.menuItems.filter { $0.id != shownItem.id }
        let popular = others.filter(\.isPopular)
        return Array((popular.isEmpty ? others : popular + others.filter { !$0.isPopular }).prefix(8))
    }

    private var groups: [DishOptionGroup] { DishOptionsCatalog.groups(for: shownItem) }

    private var selectedOptions: [SelectedDishOption] {
        groups.flatMap { group in
            group.options
                .filter { selection[group.id]?.contains($0.id) == true }
                .map { DishOptionsCatalog.select($0, in: group) }
        }
    }

    private var unitPrice: Double { shownItem.price + selectedOptions.reduce(0) { $0 + $1.price } }

    private var missingGroup: DishOptionGroup? {
        groups.first { $0.isRequired && (selection[$0.id]?.isEmpty ?? true) }
    }

    var body: some View {
        ScrollViewReader { proxy in
        ZStack(alignment: .top) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")
                        imageHeader
                        details
                    }
                    .padding(.bottom, 110)
                }
                .coordinateSpace(name: "dishScroll")
                .onPreferenceChange(DishTitleMaxYKey.self) { titleMaxY = $0 }
                .onChange(of: shownItem) { _, _ in
                    selection = [:]
                    highlightedGroup = nil
                    withAnimation { proxy.scrollTo("top", anchor: .top) }
                }

            topBar
        }
        .background(Color.white.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { addButton(proxy) }
        }
        .fullScreenCover(isPresented: $showFullImage) { fullImage }
    }

    // MARK: Image
    private var imageHeader: some View {
        ZStack(alignment: .bottomTrailing) {
            DishImageTile(imageName: shownItem.imageUrl, cornerRadius: 0)
                .frame(height: 340)
                .frame(maxWidth: .infinity)
                .clipped()

            Button { showFullImage = true } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.95))
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
            }
            .padding(16)
        }
    }

    // MARK: Texts, quantity, recommendations
    private var details: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(shownItem.name)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(key: DishTitleMaxYKey.self,
                                                   value: geo.frame(in: .named("dishScroll")).maxY)
                        }
                    )

                HStack(spacing: 10) {
                    Text(shownItem.formattedPrice)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                    if let old = shownItem.originalPrice, old > shownItem.price {
                        Text(formatTenge(old))
                            .font(.system(size: 16))
                            .strikethrough()
                            .foregroundColor(AppColor.textSecondary)
                    }
                }

                if !shownItem.description.isEmpty {
                    Text(shownItem.description)
                        .font(.system(size: 16))
                        .foregroundColor(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 14) {
                    Label(String(format: "%.1f", shownItem.rating), systemImage: "star.fill")
                        .labelStyle(TintedIconLabelStyle(tint: AppColor.ratingGold))
                    if let prep = shownItem.preparationTime {
                        Label("\(prep) \(localizationManager.currentLanguage == .en ? "min" : "мин")", systemImage: "clock")
                            .labelStyle(TintedIconLabelStyle(tint: AppColor.textSecondary))
                    }
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(AppColor.textSecondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)

            if !groups.isEmpty {
                quickPersonalization
                ForEach(groups) { group in
                    optionGroupView(group)
                        .id("group_\(group.id)")
                }
            }

            // Quantity stepper
            HStack(spacing: 28) {
                Button {
                    if quantity > 1 { quantity -= 1 }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(quantity > 1 ? AppColor.textPrimary : AppColor.textMuted)
                        .frame(width: 44, height: 44)
                }
                .disabled(quantity <= 1)
                Text("\(quantity)")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(minWidth: 24)
                Button { quantity += 1 } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(AppColor.textPrimary)
                        .frame(width: 44, height: 44)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(AppColor.searchBarBg)
            .clipShape(Capsule())
            .frame(maxWidth: .infinity)
            .padding(.top, 6)

            if !alsoOrdered.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tr("also_ordered"))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .padding(.horizontal, 20)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(alsoOrdered) { other in
                                DishCard(
                                    item: other,
                                    inCartCount: cartManager.countFor(menuItemId: other.id),
                                    onOpen: {
                                        quantity = 1
                                        shownItem = other
                                    },
                                    onAdd: {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                            cartManager.addItem(other, restaurant: restaurant)
                                        }
                                    }
                                )
                                .frame(width: 140)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
                .padding(.top, 14)
            }
        }
    }

    // MARK: Quick personalization (popular combination)
    private var popularPreset: [String: Set<String>] { DishOptionsCatalog.popularPreset(for: shownItem) }

    private var popularPresetNames: [String] {
        groups.flatMap { g in g.options.filter { popularPreset[g.id]?.contains($0.id) == true }.map(\.name) }
    }

    private var quickPersonalization: some View {
        let isOn = !popularPreset.isEmpty && selection.filter { !$0.value.isEmpty } == popularPreset
        let orderedBy = max(10, (shownItem.reviewsCount / 10) / 10 * 10)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("quick_personalization"))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                Text(tr("quick_personalization_sub"))
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.textSecondary)
            }
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    selection = isOn ? [:] : popularPreset
                    highlightedGroup = nil
                }
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        Text(String(format: tr("ordered_by_users"), orderedBy))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColor.textPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        radio(isOn)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(popularPresetNames, id: \.self) { name in
                            Text("– \(name)")
                                .font(.system(size: 13))
                                .foregroundColor(AppColor.textSecondary)
                        }
                    }
                }
                .padding(16)
                .frame(width: 250, alignment: .leading)
                .frame(minHeight: 120, alignment: .top)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(isOn ? AppColor.primary : Color.black.opacity(0.15), lineWidth: isOn ? 2 : 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    // MARK: Option group (radio / checkboxes)
    private func optionGroupView(_ group: DishOptionGroup) -> some View {
        let chosen = selection[group.id] ?? []
        let isMissing = highlightedGroup == group.id
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                    Text(group.hint)
                        .font(.system(size: 14))
                        .foregroundColor(isMissing ? AppColor.primary : AppColor.textSecondary)
                }
                Spacer()
                if group.isRequired {
                    Text(tr("option_required"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(isMissing ? .white : AppColor.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(isMissing ? AppColor.primary : AppColor.searchBarBg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
            .padding(.bottom, 6)

            ForEach(group.options) { option in
                let isOn = chosen.contains(option.id)
                let limitReached = !isOn && group.kind != .single && chosen.count >= group.maxSelection
                Button { toggle(option, in: group) } label: {
                    HStack(spacing: 12) {
                        Text(group.kind == .remove ? "\(tr("option_without")) \(option.name.lowercased())" : option.name)
                            .font(.system(size: 17))
                            .foregroundColor(limitReached ? AppColor.textMuted : AppColor.textPrimary)
                        Spacer()
                        if option.price > 0 {
                            Text("+\(formatTenge(option.price))")
                                .font(.system(size: 15))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        if group.kind == .single {
                            radio(isOn)
                        } else {
                            checkbox(isOn)
                        }
                    }
                    .padding(.vertical, 13)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(limitReached)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private func toggle(_ option: DishOption, in group: DishOptionGroup) {
        var chosen = selection[group.id] ?? []
        switch group.kind {
        case .single:
            chosen = [option.id]
        case .multiple, .remove:
            if chosen.contains(option.id) {
                chosen.remove(option.id)
            } else if chosen.count < group.maxSelection {
                chosen.insert(option.id)
            }
        }
        withAnimation(.easeInOut(duration: 0.12)) {
            selection[group.id] = chosen
            if highlightedGroup == group.id { highlightedGroup = nil }
        }
    }

    private func radio(_ isOn: Bool) -> some View {
        ZStack {
            Circle()
                .stroke(isOn ? AppColor.primary : AppColor.textMuted, lineWidth: 2)
                .frame(width: 26, height: 26)
            if isOn {
                Circle().fill(AppColor.primary).frame(width: 14, height: 14)
            }
        }
    }

    private func checkbox(_ isOn: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7)
                .stroke(isOn ? AppColor.primary : AppColor.textMuted, lineWidth: 2)
                .background(RoundedRectangle(cornerRadius: 7).fill(isOn ? AppColor.primary : Color.clear))
                .frame(width: 26, height: 26)
            if isOn {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }

    // MARK: Close button + compact title
    private var topBar: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Color.white)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.black.opacity(0.08), lineWidth: 1))
                    .shadow(color: Color.black.opacity(showCompactTitle ? 0 : 0.1), radius: 4, x: 0, y: 2)
            }
            if showCompactTitle {
                Text(shownItem.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)
                    .transition(.opacity)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(showCompactTitle ? Color.white : Color.clear)
        .animation(.easeInOut(duration: 0.15), value: showCompactTitle)
    }

    // MARK: Bottom "Add N for X ₸"
    private func addButton(_ proxy: ScrollViewProxy) -> some View {
        Button {
            if let missing = missingGroup {
                withAnimation(.easeInOut(duration: 0.3)) {
                    highlightedGroup = missing.id
                    proxy.scrollTo("group_\(missing.id)", anchor: .center)
                }
                return
            }
            cartManager.addItem(shownItem, restaurant: restaurant, quantity: quantity, options: selectedOptions)
            onAdded(shownItem, quantity)
            dismiss()
        } label: {
            Text(missingGroup.map { String(format: tr("choose_option_group"), $0.title.lowercased()) }
                 ?? String(format: tr("add_n_for"), quantity, formatTenge(unitPrice * Double(quantity))))
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(missingGroup == nil ? AppColor.primary : AppColor.textPrimary.opacity(0.35))
                .clipShape(Capsule())
                .shadow(color: AppColor.primary.opacity(0.3), radius: 8, x: 0, y: 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.white.opacity(0), Color.white], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    // MARK: Full-screen photo
    private var fullImage: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if UIImage(named: shownItem.imageUrl) != nil {
                Image(shownItem.imageUrl)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Button { showFullImage = false } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.15))
                    .clipShape(Circle())
            }
            .padding(16)
        }
    }
}

private struct TintedIconLabelStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundColor(tint)
            configuration.title
        }
    }
}

private struct DishTitleMaxYKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}
