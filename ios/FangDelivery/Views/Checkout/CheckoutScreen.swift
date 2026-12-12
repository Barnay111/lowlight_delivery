import SwiftUI

// MARK: - Checkout Screen with Localization (matching Screenshot 5)
struct CheckoutScreen: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var pricing = DeliveryPricingService.shared
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @StateObject private var apiClient = APIClient.shared
    @ObservedObject var loyalty = LoyaltyManager.shared
    
    @ObservedObject var cardsManager = SavedCardsManager.shared
    @State private var showAddCard: Bool = false
    private let selectedPaymentMethod: PaymentMethod = .payOnline
    private var paymentTitle: String {
        cardsManager.selected.map { "\(selectedPaymentMethod.title) · \($0.maskedTitle)" } ?? selectedPaymentMethod.title
    }
    private var canSubmit: Bool { cartManager.canPlaceOrder && cardsManager.selected != nil }
    @State private var showAddressPicker: Bool = false
    @State private var isSubmitting: Bool = false
    @State private var confirmedOrder: PlacedOrder? = nil
    @State private var currentStep: Int = 2 // Step 2 "Payment" as in Screenshot 5
    
    var body: some View {
        ZStack {
            AppColor.background
                .ignoresSafeArea()
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    // Step Progress Indicator: (1) Delivery - (2) Payment - (3) Review
                    localizedStepProgress
                    
                    // Delivery / Pickup switch
                    OrderTypeToggle(restaurant: cartManager.activeRestaurant)
                    if cartManager.activeRestaurant?.canDeliver == false {
                        Text(tr("pickup_only_hint"))
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    // Delivery address or pickup point
                    if cartManager.orderType == .delivery {
                        deliveryAddressCard
                    } else {
                        pickupPointCard
                    }
                    
                    // Payment Method Card (Screenshot 5)
                    paymentMethodCard
                    
                    // Venue bonuses: spend / earn
                    bonusCard

                    // Cost Breakdown Card (Screenshot 5)
                    costSummaryCard
                    
                    // Place Order Button (Screenshot 5)
                    Button(action: handlePlaceOrder) {
                        HStack(spacing: 8) {
                            if isSubmitting {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            }
                            Text(isSubmitting ? tr("placing_order") : tr("place_order"))
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(!canSubmit ? AppColor.textMuted : (isSubmitting ? AppColor.primary.opacity(0.7) : AppColor.primary))
                        .clipShape(Capsule())
                        .shadow(color: AppColor.primary.opacity(0.35), radius: 8, x: 0, y: 4)
                    }
                    .disabled(isSubmitting || !canSubmit)
                    .padding(.top, 4)
                }
                .padding(.horizontal, AppMetrics.defaultPadding)
                .padding(.top, 8)
                .padding(.bottom, 90) // tab bar inset
            }
        }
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
                Text(tr("checkout"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
            }
        }
        .sheet(isPresented: $showAddressPicker) {
            AddressPickerSheet()
        }
        .task { await loyalty.refresh() }
        .onAppear {
            // A pickup-only venue (no couriers of its own) cannot take a delivery order.
            if cartManager.activeRestaurant?.canDeliver == false { cartManager.orderType = .pickup }
        }
        .task(id: deliveryQuoteKey) {
            if cartManager.orderType == .delivery { cartManager.refreshDeliveryQuote() }
        }
        .fullScreenCover(item: $confirmedOrder) { order in
            OrderConfirmationView(order: order) {
                cartManager.clearCart()
                dismiss()
            }
        }
    }
    
    // MARK: - Step Progress Indicator
    private var localizedStepProgress: some View {
        HStack(spacing: 8) {
            stepItem(number: 1, title: tr("step_receive"), isActive: currentStep == 1, isCompleted: currentStep > 1)
            
            dashLine(isPassed: currentStep >= 2)
            
            stepItem(number: 2, title: tr("step_payment"), isActive: currentStep == 2, isCompleted: currentStep > 2)
            
            dashLine(isPassed: currentStep >= 3)
            
            stepItem(number: 3, title: tr("step_review"), isActive: currentStep == 3, isCompleted: false)
        }
        .padding(.vertical, 10)
    }
    
    private func stepItem(number: Int, title: String, isActive: Bool, isCompleted: Bool) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(isActive ? AppColor.primary : (isCompleted ? AppColor.primary.opacity(0.15) : Color.white))
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .stroke(isActive ? AppColor.primary : AppColor.textMuted, lineWidth: 1.2)
                    )
                
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppColor.primary)
                } else {
                    Text("\(number)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(isActive ? .white : AppColor.textSecondary)
                }
            }
            
            Text(title)
                .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                .foregroundColor(isActive ? AppColor.textPrimary : AppColor.textSecondary)
        }
    }
    
    private func dashLine(isPassed: Bool) -> some View {
        Rectangle()
            .fill(isPassed ? AppColor.primary.opacity(0.5) : AppColor.textMuted.opacity(0.4))
            .frame(height: 1)
            .frame(maxWidth: 24)
    }
    
    // MARK: - Delivery Address Card
    private var deliveryAddressCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("delivery_address"))
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppColor.textPrimary)
            
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(locationManager.label)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                    
                    Text(locationManager.selectedAddress)
                        .font(.system(size: 13))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(2)
                }
                
                Spacer()
                
                Button(action: { showAddressPicker = true }) {
                    Text(tr("change"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColor.primary)
                }
            }
            
            HStack(spacing: 6) {
                Text(tr("time"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                
                Text(cartManager.activeRestaurant?.deliveryTimeDisplay ?? (localizationManager.currentLanguage == .en ? "35 - 40 min" : "35 - 40 мин"))
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textPrimary)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
    }
    
    // MARK: - Pickup Point Card
    private var pickupPointCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("pickup_point"))
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppColor.textPrimary)
            
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bag")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AppColor.primary)
                    .frame(width: 36, height: 36)
                    .background(AppColor.primaryLight)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(cartManager.activeRestaurantName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                    
                    Text(cartManager.activeRestaurant?.address ?? "")
                        .font(.system(size: 13))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(2)
                }
            }
            
            HStack(spacing: 6) {
                Text(tr("ready_in"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                
                Text(cartManager.activeRestaurant?.pickupTimeDisplay ?? "")
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textPrimary)
            }
            .padding(.top, 2)
            
            Text(tr("pickup_hint"))
                .font(.system(size: 12))
                .foregroundColor(AppColor.textSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
    }
    
    // MARK: - Payment Method Card (card only)
    private var paymentMethodCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("payment_method"))
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppColor.textPrimary)

            ForEach(cardsManager.cards) { card in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { cardsManager.selectedId = card.id }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "creditcard")
                            .font(.system(size: 16))
                            .foregroundColor(AppColor.textPrimary)
                            .frame(width: 24)
                        Text(card.maskedTitle)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(AppColor.textPrimary)
                        Spacer()
                        let isOn = cardsManager.selected?.id == card.id
                        ZStack {
                            Circle()
                                .stroke(isOn ? AppColor.primary : AppColor.textMuted, lineWidth: 1.5)
                                .frame(width: 20, height: 20)
                            if isOn {
                                Circle().fill(AppColor.primary).frame(width: 10, height: 10)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            }

            Button { showAddCard = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(AppColor.primary)
                        .frame(width: 24)
                    Text(tr("add_card"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.primary)
                    Spacer()
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())

            if cardsManager.cards.isEmpty {
                Text(tr("add_card_to_order"))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.primary)
            }
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
        .sheet(isPresented: $showAddCard) { AddCardView() }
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
    
    // MARK: - Venue bonuses
    /// Shown when the venue runs a program or the client still has bonuses there
    @ViewBuilder
    private var bonusCard: some View {
        if let restaurant = cartManager.activeRestaurant {
            let balance = loyalty.balance(for: restaurant.id)
            let available = loyalty.maxRedeemable(restaurant: restaurant, itemsTotal: cartManager.subtotal)
            if restaurant.loyalty != nil || balance > 0 {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "gift.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AppColor.primary)
                            .frame(width: 38, height: 38)
                            .background(AppColor.primary.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("bonus_title"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                            Text("\(tr("bonus_balance")): \(formatTenge(balance))")
                                .font(.system(size: 12))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        Spacer()
                        Toggle("", isOn: $cartManager.useBonuses)
                            .labelsHidden()
                            .tint(AppColor.primary)
                            .disabled(available <= 0)
                    }
                    if available > 0 {
                        Text(String(format: tr("bonus_can_spend"), formatTenge(available)))
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                    } else if balance <= 0 {
                        Text(tr("bonus_none_yet"))
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                    }
                    if cartManager.bonusToEarn > 0 {
                        Text(String(format: tr("bonus_will_earn"), formatTenge(cartManager.bonusToEarn)))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(AppColor.discountGreen)
                    }
                }
                .padding(16)
                .background(AppColor.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                .cardShadow()
            }
        }
    }

    // MARK: - Cost Summary (Screenshot 5)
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
                    Label(tr("venue_courier_note"), systemImage: "bicycle")
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            
            if cartManager.appliedSmallOrderFee > 0 {
                HStack {
                    Text(tr("small_order_fee"))
                        .font(.system(size: 14))
                        .foregroundColor(AppColor.textPrimary)
                    Spacer()
                    Text(formatTenge(cartManager.appliedSmallOrderFee))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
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
            
            if cartManager.bonusToSpend > 0 {
                HStack {
                    Text(tr("bonus_paid_with"))
                        .font(.system(size: 14))
                        .foregroundColor(AppColor.discountGreen)
                    Spacer()
                    Text("-\(formatTenge(cartManager.bonusToSpend))")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColor.discountGreen)
                }
            }
            
            Divider()
                .background(AppColor.divider)
                .padding(.vertical, 2)
            
            HStack {
                Text(tr("total"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                Spacer()
                Text(formatTenge(cartManager.totalToPay))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
            }
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
    }
    
    // MARK: - Handle Place Order
    private func handlePlaceOrder() {
        isSubmitting = true
        let type = cartManager.orderType
        let restaurant = cartManager.activeRestaurant
        let address = type == .delivery ? locationManager.selectedAddress : (restaurant?.address ?? "")
        let fallbackEst = localizationManager.currentLanguage == .en ? "35 - 40 min" : "35 - 40 мин"
        let est = restaurant?.timeDisplay(for: type) ?? fallbackEst
        let orderedItems = cartManager.items
        let orderedRestaurantId = cartManager.activeRestaurantId
        let itemsTotal = cartManager.subtotal
        let bonusToSpend = cartManager.bonusToSpend
        let bonusToEarn = cartManager.bonusToEarn
        Task {
            let order = try? await apiClient.placeOrder(
                restaurantId: cartManager.activeRestaurantId,
                restaurantName: cartManager.activeRestaurantName,
                items: cartManager.items,
                subtotal: cartManager.subtotal,
                deliveryFee: cartManager.appliedDeliveryFee + cartManager.appliedSmallOrderFee,
                discount: cartManager.discount,
                total: cartManager.totalToPay,
                orderType: type,
                deliveryAddress: address,
                estimatedTime: est,
                paymentMethod: selectedPaymentMethod,
                bonusToSpend: bonusToSpend,
                bonusToEarn: bonusToEarn
            )
            
            await MainActor.run {
                self.isSubmitting = false
                if let order {
                    self.confirmedOrder = order
                } else {
                    self.confirmedOrder = PlacedOrder(
                        id: "#\(Int.random(in: 100000...999999))",
                        restaurantName: cartManager.activeRestaurantName,
                        itemsCount: cartManager.totalItemCount,
                        subtotal: cartManager.subtotal,
                        deliveryFee: cartManager.appliedDeliveryFee + cartManager.appliedSmallOrderFee,
                        discount: cartManager.discount,
                        total: cartManager.totalToPay,
                        address: address,
                        paymentMethod: paymentTitle,
                        orderType: type.rawValue,
                        status: "Confirmed",
                        createdAt: Date(),
                        estimatedDeliveryTime: est,
                        bonusSpent: bonusToSpend,
                        bonusToEarn: bonusToEarn,
                        isOnServer: false
                    )
                }
                if let placed = self.confirmedOrder {
                    OrderHistoryManager.shared.add(placed, restaurantId: orderedRestaurantId, items: orderedItems)
                    if placed.isOnServer == true {
                        Task { await loyalty.refresh() }
                    } else if let restaurant {
                        loyalty.recordOfflineOrder(orderId: placed.id, restaurant: restaurant,
                                                   itemsTotal: itemsTotal, bonusSpent: placed.bonusSpent ?? 0)
                    }
                }
            }
        }
    }
}

// MARK: - Order Confirmation Modal View with Localization
struct OrderConfirmationView: View {
    let order: PlacedOrder
    var onDismiss: () -> Void
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        ZStack {
            AppColor.background
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                Spacer()
                
                // Animated Success Checkmark
                ZStack {
                    Circle()
                        .fill(AppColor.primary.opacity(0.12))
                        .frame(width: 100, height: 100)
                    
                    Circle()
                        .fill(AppColor.primary)
                        .frame(width: 72, height: 72)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                }
                
                VStack(spacing: 8) {
                    Text(tr("order_success_title"))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                    
                    Text("\(tr("order_id")): \(order.id)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(AppColor.textSecondary)
                }
                
                // Order Summary Card
                VStack(spacing: 12) {
                    HStack {
                        Text("Ресторан")
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.restaurantName)
                            .fontWeight(.semibold)
                    }
                    HStack {
                        Text(order.orderType == OrderType.pickup.rawValue ? tr("ready_in") : tr("estimated_arrival"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.estimatedDeliveryTime)
                            .fontWeight(.semibold)
                            .foregroundColor(AppColor.primary)
                    }
                    HStack {
                        Text(order.orderType == OrderType.pickup.rawValue ? tr("pickup_point") : tr("delivery_address"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.address)
                            .font(.system(size: 13))
                            .lineLimit(1)
                    }
                    if order.orderType == OrderType.delivery.rawValue {
                        HStack {
                            Text(tr("delivered_by"))
                                .foregroundColor(AppColor.textSecondary)
                            Spacer()
                            Text(tr("venue_courier_short"))
                                .fontWeight(.medium)
                        }
                    }
                    HStack {
                        Text(tr("payment_method"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.paymentMethod)
                            .fontWeight(.medium)
                    }
                    if let spent = order.bonusSpent, spent > 0 {
                        HStack {
                            Text(tr("bonus_paid_with"))
                                .foregroundColor(AppColor.textSecondary)
                            Spacer()
                            Text("-\(formatTenge(spent))")
                                .fontWeight(.medium)
                                .foregroundColor(AppColor.discountGreen)
                        }
                    }
                    if let earn = order.bonusToEarn, earn > 0 {
                        HStack {
                            Text(tr("bonus_after_delivery"))
                                .foregroundColor(AppColor.textSecondary)
                            Spacer()
                            Text("+\(formatTenge(earn))")
                                .fontWeight(.medium)
                                .foregroundColor(AppColor.discountGreen)
                        }
                    }
                    Divider()
                    HStack {
                        Text(tr("amount_paid"))
                            .font(.system(size: 16, weight: .bold))
                        Spacer()
                        Text(formatTenge(order.total))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(AppColor.primary)
                    }
                }
                .font(.system(size: 14))
                .padding(20)
                .background(AppColor.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
                .cardShadow()
                .padding(.horizontal, 20)
                
                Spacer()
                
                // Back to Home Button
                Button(action: onDismiss) {
                    Text(tr("back_to_home"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(AppColor.primary)
                        .clipShape(Capsule())
                        .shadow(color: AppColor.primary.opacity(0.35), radius: 8, x: 0, y: 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }
}
