import SwiftUI

// MARK: - Cart Screen with Localization (matching Screenshot 4)
struct CartScreen: View {
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var pricing = DeliveryPricingService.shared
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var navigateToCheckout: Bool = false
    @State private var isEditing: Bool = false
    
    var onExploreFood: () -> Void = {}
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background
                    .ignoresSafeArea()
                
                if cartManager.items.isEmpty {
                    emptyCartView
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 22) {
                            headerView
                            cartItemsList
                            costSummary

                            Button(action: {
                                navigateToCheckout = true
                            }) {
                                Text(tr("proceed_to_checkout"))
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 54)
                                    .background(cartManager.canPlaceOrder ? AppColor.primary : AppColor.textMuted)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .shadow(color: AppColor.primary.opacity(cartManager.canPlaceOrder ? 0.3 : 0), radius: 8, x: 0, y: 4)
                            }
                            .disabled(!cartManager.canPlaceOrder)
                        }
                        .padding(.horizontal, AppMetrics.defaultPadding)
                        .padding(.top, 8)
                        .padding(.bottom, 95) // tab bar inset
                    }
                }
            }
            .navigationBarHidden(true)
            .task(id: deliveryQuoteKey) {
                if cartManager.orderType == .delivery { cartManager.refreshDeliveryQuote() }
            }
            .navigationDestination(isPresented: $navigateToCheckout) {
                CheckoutScreen()
            }
        }
    }
    
    // MARK: - Header
    private var headerView: some View {
        HStack {
            Text(tr("your_cart"))
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(AppColor.textPrimary)
            Spacer()
            Button(action: {
                withAnimation { isEditing.toggle() }
            }) {
                Text(isEditing ? tr("done") : tr("edit"))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(AppColor.primary)
            }
        }
        .padding(.top, 8)
    }
    
    // MARK: - Cart Items List (plain rows, photo in a white shadowed tile)
    private var cartItemsList: some View {
        VStack(spacing: 18) {
            ForEach(cartManager.items) { item in
                HStack(spacing: 16) {
                    FoodVisualView(type: item.menuItem.imageUrl, size: 76)
                        .padding(4)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: Color.black.opacity(0.10), radius: 6, x: 0, y: 3)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.menuItem.name)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(AppColor.textPrimary)
                            .lineLimit(2)

                        if !item.options.isEmpty {
                            Text(item.optionsSummary)
                                .font(.system(size: 12))
                                .foregroundColor(AppColor.textSecondary)
                                .lineLimit(2)
                        }

                        if !item.menuItem.isNew {
                            HStack(spacing: 4) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(AppColor.ratingGold)
                                Text(String(format: "%.1f", item.menuItem.rating))
                                    .font(.system(size: 13))
                                    .foregroundColor(AppColor.textSecondary)
                            }
                        }

                        Text(formatTenge(item.unitPrice))
                            .font(.system(size: 14))
                            .foregroundColor(AppColor.textSecondary)
                    }

                    Spacer(minLength: 8)

                    if isEditing {
                        Button(action: {
                            withAnimation { cartManager.removeItem(id: item.id) }
                        }) {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                                .padding(8)
                        }
                    } else {
                        plainStepper(item)
                    }
                }
            }
        }
    }

    /// "−  1  +" without a background, as in the mockup
    private func plainStepper(_ item: CartItem) -> some View {
        HStack(spacing: 14) {
            Button { cartManager.decrement(item: item) } label: {
                Image(systemName: "minus")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 24, height: 24)
            }
            Text("\(item.quantity)")
                .font(.system(size: 15))
                .frame(minWidth: 14)
            Button { cartManager.increment(item: item) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 24, height: 24)
            }
        }
        .foregroundColor(AppColor.textPrimary)
        .buttonStyle(.plain)
    }
    
    // MARK: - Delivery price hint (taxi-style tariff / errors)
    @ViewBuilder
    private var deliveryQuoteHint: some View {
        switch cartManager.deliveryQuoteState {
        case .outOfZone:
            Text(tr("out_of_zone_hint"))
                .font(.system(size: 12))
                .foregroundColor(AppColor.primary)
        case .failed:
            Text(tr("address_not_found_hint"))
                .font(.system(size: 12))
                .foregroundColor(AppColor.primary)
        case .ready(let quote):
            DeliveryQuoteDetails(quote: quote)
        case .loading, .none:
            Text(tr("calculating_fee"))
                .font(.system(size: 12))
                .foregroundColor(AppColor.textSecondary)
        }
    }
    
    private var deliveryQuoteKey: String {
        "\(cartManager.activeRestaurantId)|\(locationManager.selectedAddress)|\(cartManager.orderType.rawValue)|\(Int(cartManager.subtotal))"
    }
    
    // MARK: - Cost Summary (plain rows, no card)
    private func summaryRow(_ title: String, _ value: String, color: Color = AppColor.textPrimary) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .medium))
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .semibold))
        }
        .foregroundColor(color)
    }

    private var costSummary: some View {
        VStack(spacing: 16) {
            summaryRow(tr("subtotal"), formatTenge(cartManager.subtotal))

            if cartManager.orderType == .delivery {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(tr("delivery_fee"))
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(AppColor.textPrimary)
                        Spacer()
                        DeliveryFeeValue(state: cartManager.deliveryQuoteState, font: .system(size: 16, weight: .semibold))
                    }
                    deliveryQuoteHint
                }
            }

            if cartManager.appliedSmallOrderFee > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    summaryRow(tr("small_order_fee"), formatTenge(cartManager.appliedSmallOrderFee))
                    if let threshold = cartManager.deliveryQuoteState?.quote?.smallOrderThreshold, threshold > 0 {
                        Text(tr("small_order_hint").replacingOccurrences(of: "{amount}", with: formatTenge(threshold)))
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
            }

            if cartManager.discount > 0 {
                summaryRow(tr("discount"), "-\(formatTenge(cartManager.discount))", color: AppColor.discountGreen)
            }

            HStack {
                Text(tr("total"))
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Text(formatTenge(cartManager.total))
                    .font(.system(size: 18, weight: .bold))
            }
            .foregroundColor(AppColor.textPrimary)
            .padding(.top, 8)
        }
    }
    
    // MARK: - Empty Cart View
    private var emptyCartView: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 64))
                .foregroundColor(AppColor.textMuted)
            
            Text(tr("cart_empty_title"))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(AppColor.textPrimary)
            
            Text(tr("cart_empty_subtitle"))
                .font(.system(size: 14))
                .foregroundColor(AppColor.textSecondary)
            
            Button(action: onExploreFood) {
                Text(tr("cart_browse_venues"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.primary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(AppColor.primaryLight)
                    .clipShape(Capsule())
            }
            .padding(.top, 8)
        }
        .padding()
    }
}
