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
                        VStack(spacing: 16) {
                            // Header: Your Cart & Edit (Screenshot 4)
                            headerView
                            
                            // Cart Items List
                            cartItemsList
                            
                            // Delivery / Pickup switch
                            OrderTypeToggle()
                            
                            // Cost Summary Breakdown (Screenshot 4)
                            costSummaryCard
                            
                            // Primary Action Button (Screenshot 4: Proceed to checkout)
                            Button(action: {
                                navigateToCheckout = true
                            }) {
                                Text(tr("proceed_to_checkout"))
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(cartManager.canPlaceOrder ? AppColor.primary : AppColor.textMuted)
                                    .clipShape(Capsule())
                                    .shadow(color: AppColor.primary.opacity(cartManager.canPlaceOrder ? 0.35 : 0), radius: 8, x: 0, y: 4)
                            }
                            .disabled(!cartManager.canPlaceOrder)
                            .padding(.top, 4)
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
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(AppColor.textPrimary)
            
            Spacer()
            
            Button(action: {
                withAnimation {
                    isEditing.toggle()
                }
            }) {
                Text(isEditing ? tr("done") : tr("edit"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.primary)
            }
        }
        .padding(.vertical, 6)
    }
    
    // MARK: - Cart Items List
    private var cartItemsList: some View {
        VStack(spacing: 12) {
            ForEach(cartManager.items) { item in
                HStack(spacing: 14) {
                    // Thumbnail
                    FoodVisualView(type: item.menuItem.imageUrl, size: 70)
                    
                    // Item details
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.menuItem.name)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(AppColor.textPrimary)
                            .lineLimit(1)
                        
                        if !item.options.isEmpty {
                            Text(item.optionsSummary)
                                .font(.system(size: 12))
                                .foregroundColor(AppColor.textSecondary)
                                .lineLimit(2)
                        }
                        
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 11))
                                .foregroundColor(AppColor.ratingGold)
                            
                            Text(String(format: "%.1f", item.menuItem.rating))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        
                        Text(formatTenge(item.unitPrice))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                    }
                    
                    Spacer()
                    
                    if isEditing {
                        Button(action: {
                            withAnimation {
                                cartManager.removeItem(id: item.id)
                            }
                        }) {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                                .padding(8)
                        }
                    } else {
                        // Stepper: - 1 + (Screenshot 4)
                        QuantityStepper(
                            quantity: item.quantity,
                            onIncrement: { cartManager.increment(item: item) },
                            onDecrement: { cartManager.decrement(item: item) }
                        )
                    }
                }
                .padding(12)
                .background(AppColor.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                .cardShadow()
            }
        }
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
        case .ready:
            if DeliveryTariff.flatFee == nil {
                Text(tr("delivery_tariff_hint"))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
            }
        case .loading, .none:
            Text(tr("calculating_fee"))
                .font(.system(size: 12))
                .foregroundColor(AppColor.textSecondary)
        }
    }
    
    private var deliveryQuoteKey: String {
        "\(cartManager.activeRestaurantId)|\(locationManager.selectedAddress)|\(cartManager.orderType.rawValue)"
    }
    
    // MARK: - Cost Summary (Screenshot 4)
    private var costSummaryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text(tr("subtotal"))
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.textPrimary)
                Spacer()
                Text(formatTenge(cartManager.subtotal))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
            }
            
            if cartManager.orderType == .delivery {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(tr("delivery_fee"))
                            .font(.system(size: 14))
                            .foregroundColor(AppColor.textPrimary)
                        if case .ready(let quote) = cartManager.deliveryQuoteState, let distance = quote.distanceDisplay {
                            Text("· \(distance)")
                                .font(.system(size: 13))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        Spacer()
                        DeliveryFeeValue(state: cartManager.deliveryQuoteState)
                    }
                    deliveryQuoteHint
                }
            }
            
            HStack {
                Text(tr("discount"))
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.discountGreen)
                Spacer()
                Text("-\(formatTenge(cartManager.discount))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.discountGreen)
            }
            
            Divider()
                .background(AppColor.divider)
                .padding(.vertical, 2)
            
            HStack {
                Text(tr("total"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                Spacer()
                Text(formatTenge(cartManager.total))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
            }
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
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
            
            Button(action: {
                cartManager.populateInitialMockCart()
            }) {
                Text(tr("restore_demo_items"))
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
