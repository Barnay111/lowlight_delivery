import SwiftUI

// MARK: - Dish image tile (light background, used in cards and the dish sheet)
struct DishImageTile: View {
    let imageName: String
    var cornerRadius: CGFloat = 18

    var body: some View {
        Color(hex: "#F2F3F5")
            .overlay {
                if CatalogImage.exists(imageName) {
                    CatalogImage(source: imageName)
                } else {
                    Image(systemName: "fork.knife")
                        .font(.system(size: 28))
                        .foregroundColor(AppColor.textMuted)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

// MARK: - Dish detail sheet (opens on tap)
/// Layout: photo with a close button · rating and description · option groups with checkboxes
/// (and a "− 1 +" per chosen option where several are allowed) · "You may also like" grid ·
/// pinned bottom bar with name, weight, price, quantity and the add button.
struct DishDetailSheet: View {
    let item: FoodMenuItem
    let restaurant: Restaurant
    var onAdded: (FoodMenuItem, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var quantity = 1
    @State private var showFullImage = false
    @State private var descriptionExpanded = false
    @State private var shownItem: FoodMenuItem
    /// groupId → optionId → how many
    @State private var selection: [String: [String: Int]] = [:]
    @State private var highlightedGroup: String? = nil

    private static let pageBackground = Color(hex: "#F2F3F5")

    init(item: FoodMenuItem, restaurant: Restaurant, onAdded: @escaping (FoodMenuItem, Int) -> Void) {
        self.item = item
        self.restaurant = restaurant
        self.onAdded = onAdded
        _shownItem = State(initialValue: item)
    }

    private var suggestions: [FoodMenuItem] {
        let others = restaurant.menuItems.filter { $0.id != shownItem.id }
        let popular = others.filter(\.isPopular)
        return Array((popular + others.filter { !$0.isPopular }).prefix(12))
    }

    private var groups: [DishOptionGroup] { DishOptionsCatalog.groups(for: shownItem) }

    private var selectedOptions: [SelectedDishOption] {
        groups.flatMap { group in
            group.options.compactMap { option -> SelectedDishOption? in
                guard let count = selection[group.id]?[option.id], count > 0 else { return nil }
                return DishOptionsCatalog.select(option, in: group, quantity: count)
            }
        }
    }

    private var unitPrice: Double { shownItem.price + selectedOptions.reduce(0) { $0 + $1.totalPrice } }

    private func chosenCount(_ group: DishOptionGroup) -> Int {
        (selection[group.id] ?? [:]).values.reduce(0, +)
    }

    private var missingGroup: DishOptionGroup? {
        groups.first { $0.isRequired && chosenCount($0) == 0 }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .topTrailing) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        Color.clear.frame(height: 0).id("top")
                        infoCard
                        if !groups.isEmpty { optionsCard }
                        if !suggestions.isEmpty { suggestionsCard }
                    }
                    .padding(.bottom, 16)
                }
                .background(Self.pageBackground)
                .onChange(of: shownItem) { _, _ in
                    selection = [:]
                    quantity = 1
                    descriptionExpanded = false
                    highlightedGroup = nil
                    withAnimation { proxy.scrollTo("top", anchor: .top) }
                }

                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
                .padding(16)
            }
            .safeAreaInset(edge: .bottom) { bottomBar(proxy) }
        }
        .background(Self.pageBackground.ignoresSafeArea())
        .fullScreenCover(isPresented: $showFullImage) { fullImage }
        .venueSwitchAlert(fromSheet: true)
    }

    // MARK: Photo · badges · rating · description
    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            DishImageTile(imageName: shownItem.imageUrl, cornerRadius: 0)
                .frame(height: 320)
                .frame(maxWidth: .infinity)
                .clipped()
                .contentShape(Rectangle())
                .onTapGesture { if CatalogImage.exists(shownItem.imageUrl) { showFullImage = true } }

            VStack(alignment: .leading, spacing: 12) {
                badges

                Text(shownItem.name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)

                if !shownItem.isNew {
                    HStack(spacing: 5) {
                        Image(systemName: "hand.thumbsup.fill")
                            .font(.system(size: 14))
                        Text("\(Int((shownItem.rating * 20).rounded()))%")
                            .font(.system(size: 16, weight: .bold))
                        Text("(\(shownItem.reviewsCount))")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(AppColor.textSecondary)
                    }
                    .foregroundColor(AppColor.textPrimary)
                }

                if !shownItem.description.isEmpty {
                    descriptionText
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .background(AppColor.cardBackground)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24))
    }

    @ViewBuilder
    private var badges: some View {
        let discount: Int? = shownItem.originalPrice.flatMap { old in
            old > shownItem.price ? Int(((1 - shownItem.price / old) * 100).rounded()) : nil
        }
        if shownItem.isPopular || discount != nil || shownItem.isNew {
            HStack(spacing: 6) {
                if let discount {
                    badge("−\(discount)%", color: Color(hex: "#E53935"))
                }
                if shownItem.isPopular {
                    badge(tr("dish_badge_popular"), color: AppColor.primary)
                }
                if shownItem.isNew {
                    badge(tr("new_badge"), color: AppColor.discountGreen)
                }
            }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    /// Three lines with "Всё описание", the whole text with "Свернуть"
    private var descriptionText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(shownItem.description)
                .font(.system(size: 16))
                .foregroundColor(AppColor.textPrimary)
                .lineLimit(descriptionExpanded ? nil : 3)
                .fixedSize(horizontal: false, vertical: true)
            if shownItem.description.count > 110 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { descriptionExpanded.toggle() }
                } label: {
                    Text(tr(descriptionExpanded ? "dish_show_less" : "dish_show_more"))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Options
    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(groups) { group in
                optionGroupView(group)
                    .id("group_\(group.id)")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func optionGroupView(_ group: DishOptionGroup) -> some View {
        let isMissing = highlightedGroup == group.id
        let full = group.kind != .single && chosenCount(group) >= group.maxSelection
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.title.uppercased())
                    .font(.system(size: 13, weight: .semibold))
                    .kerning(1.2)
                    .foregroundColor(AppColor.textSecondary)
                if group.isRequired {
                    Text(tr("option_required"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(isMissing ? .white : AppColor.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(isMissing ? AppColor.primary : AppColor.primaryLight)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
            Text(group.hint)
                .font(.system(size: 13))
                .foregroundColor(isMissing ? AppColor.primary : AppColor.textSecondary)
                .padding(.bottom, 6)

            ForEach(group.options) { option in
                optionRow(option, in: group, blocked: full && (selection[group.id]?[option.id] ?? 0) == 0)
            }
        }
    }

    private func optionRow(_ option: DishOption, in group: DishOptionGroup, blocked: Bool) -> some View {
        let count = selection[group.id]?[option.id] ?? 0
        let isOn = count > 0
        let title = group.kind == .remove ? "\(tr("option_without")) \(option.name.lowercased())" : option.name
        return HStack(spacing: 14) {
            Button { toggle(option, in: group) } label: {
                HStack(spacing: 14) {
                    checkbox(isOn)
                    HStack(spacing: 6) {
                        Text(title)
                            .foregroundColor(blocked ? AppColor.textMuted : AppColor.textPrimary)
                        if group.kind != .remove {
                            Text("+\(formatTenge(option.price))")
                                .foregroundColor(AppColor.textSecondary)
                        }
                    }
                    .font(.system(size: 16))
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(blocked)

            // Several of the same option, as long as the group allows it
            if isOn, case .multiple = group.kind {
                HStack(spacing: 16) {
                    Button { change(option, in: group, by: -1) } label: {
                        Image(systemName: "minus").frame(width: 24, height: 24)
                    }
                    Text("\(count)")
                        .font(.system(size: 16, weight: .medium))
                        .frame(minWidth: 14)
                    Button { change(option, in: group, by: 1) } label: {
                        Image(systemName: "plus").frame(width: 24, height: 24)
                    }
                    .disabled(chosenCount(group) >= group.maxSelection)
                    .opacity(chosenCount(group) >= group.maxSelection ? 0.3 : 1)
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(AppColor.textPrimary)
                .buttonStyle(.plain)
            }
        }
    }

    private func toggle(_ option: DishOption, in group: DishOptionGroup) {
        var chosen = selection[group.id] ?? [:]
        switch group.kind {
        case .single:
            chosen = [option.id: 1]
        case .multiple, .remove:
            if chosen[option.id, default: 0] > 0 {
                chosen[option.id] = nil
            } else if chosen.values.reduce(0, +) < group.maxSelection {
                chosen[option.id] = 1
            }
        }
        withAnimation(.easeInOut(duration: 0.12)) {
            selection[group.id] = chosen
            if highlightedGroup == group.id { highlightedGroup = nil }
        }
    }

    private func change(_ option: DishOption, in group: DishOptionGroup, by delta: Int) {
        var chosen = selection[group.id] ?? [:]
        let next = chosen[option.id, default: 0] + delta
        guard delta < 0 || chosen.values.reduce(0, +) < group.maxSelection else { return }
        chosen[option.id] = next > 0 ? next : nil
        withAnimation(.easeInOut(duration: 0.12)) { selection[group.id] = chosen }
    }

    private func checkbox(_ isOn: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(isOn ? AppColor.primary : Color(hex: "#EDEEF0"))
                .frame(width: 28, height: 28)
            if isOn {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }

    // MARK: "You may also like" grid
    private var suggestionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("you_may_like"))
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(AppColor.textPrimary)
                .padding(.horizontal, 20)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3),
                      alignment: .leading, spacing: 18) {
                ForEach(suggestions) { other in
                    suggestionCell(other)
                }
            }
            .padding(.horizontal, 10)
        }
        .padding(.vertical, 20)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func suggestionCell(_ other: FoodMenuItem) -> some View {
        let inCart = cartManager.countFor(menuItemId: other.id)
        return VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .bottomTrailing) {
                DishImageTile(imageName: other.imageUrl, cornerRadius: 18)
                    .aspectRatio(0.9, contentMode: .fit)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        _ = cartManager.addItem(other, restaurant: restaurant, fromSheet: true)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(inCart > 0 ? AppColor.primary : Color.white)
                            .frame(width: 36, height: 36)
                            .shadow(color: Color.black.opacity(0.15), radius: 4, x: 0, y: 2)
                        if inCart > 0 {
                            Text("\(inCart)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                        } else {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .padding(6)
            }
            .padding(.bottom, 4)

            Text(other.formattedPrice)
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(AppColor.textPrimary)
            Text(other.name)
                .font(.system(size: 14))
                .foregroundColor(AppColor.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if let weight = other.weight {
                Text(weight)
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
            }
            if other.isPopular {
                Text(tr("dish_badge_popular"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(AppColor.primary)
            }
        }
        .padding(.horizontal, 2)
        .contentShape(Rectangle())
        .onTapGesture { shownItem = other }
    }

    // MARK: Pinned bottom bar: name · weight · price, then quantity and add
    private func bottomBar(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(shownItem.name)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)
                if let weight = shownItem.weight {
                    Text(weight)
                        .font(.system(size: 14))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(formatTenge(unitPrice * Double(quantity)))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
            }

            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    Button { if quantity > 1 { quantity -= 1 } } label: {
                        Image(systemName: "minus")
                            .frame(width: 48, height: 54)
                            .foregroundColor(quantity > 1 ? AppColor.textPrimary : AppColor.textMuted)
                    }
                    .disabled(quantity <= 1)
                    Text("\(quantity)")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                        .frame(minWidth: 28)
                    Button { quantity += 1 } label: {
                        Image(systemName: "plus")
                            .frame(width: 48, height: 54)
                            .foregroundColor(AppColor.textPrimary)
                    }
                }
                .font(.system(size: 18, weight: .medium))
                .buttonStyle(.plain)
                .background(Self.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Button {
                    if let missing = missingGroup {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            highlightedGroup = missing.id
                            proxy.scrollTo("group_\(missing.id)", anchor: .center)
                        }
                        return
                    }
                    let (dish, count) = (shownItem, quantity)
                    let finish = {
                        onAdded(dish, count)
                        dismiss()
                    }
                    // Another venue's dishes in the cart → asked first, closes once added
                    if cartManager.addItem(dish, restaurant: restaurant, quantity: count, options: selectedOptions,
                                           fromSheet: true, onAdded: finish) {
                        finish()
                    }
                } label: {
                    Text(tr(missingGroup == nil ? "dish_add" : "dish_choose_options"))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(missingGroup == nil ? .white : AppColor.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(missingGroup == nil ? AppColor.primary : AppColor.primaryLight)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                .fill(AppColor.cardBackground)
                .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: Full-screen photo
    private var fullImage: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if CatalogImage.exists(shownItem.imageUrl) {
                CatalogImage(source: shownItem.imageUrl, contentMode: .fit)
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
