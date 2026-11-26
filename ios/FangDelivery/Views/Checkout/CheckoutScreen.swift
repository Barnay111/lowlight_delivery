import SwiftUI

// MARK: - Checkout Screen with Localization (matching Screenshot 5)
struct CheckoutScreen: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @StateObject private var apiClient = APIClient.shared
    
    @State private var selectedPaymentMethod: PaymentMethod = .cashOnDelivery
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
                    
                    // Delivery Address Card (Screenshot 5)
                    deliveryAddressCard
                    
                    // Payment Method Card (Screenshot 5)
                    paymentMethodCard
                    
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
                        .background(isSubmitting ? AppColor.primary.opacity(0.7) : AppColor.primary)
                        .clipShape(Capsule())
                        .shadow(color: AppColor.primary.opacity(0.35), radius: 8, x: 0, y: 4)
                    }
                    .disabled(isSubmitting)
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
            addressSelectionSheet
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
            stepItem(number: 1, title: tr("step_delivery"), isActive: currentStep == 1, isCompleted: currentStep > 1)
            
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
                
                Text(localizationManager.currentLanguage == .en ? "35 - 40 min" : "35 - 40 мин")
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
    
    // MARK: - Payment Method Card (Screenshot 5)
    private var paymentMethodCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("payment_method"))
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppColor.textPrimary)
            
            // Cash on delivery
            paymentOptionRow(
                method: .cashOnDelivery,
                title: tr("cash_on_delivery"),
                systemIcon: "banknote"
            )
            
            // Pay online
            paymentOptionRow(
                method: .payOnline,
                title: tr("pay_online"),
                systemIcon: "creditcard"
            )
        }
        .padding(16)
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
        .cardShadow()
    }
    
    private func paymentOptionRow(method: PaymentMethod, title: String, systemIcon: String) -> some View {
        Button(action: {
            withAnimation(.easeInOut(duration: 0.15)) {
                selectedPaymentMethod = method
            }
        }) {
            HStack(spacing: 12) {
                Image(systemName: systemIcon)
                    .font(.system(size: 16))
                    .foregroundColor(AppColor.textPrimary)
                    .frame(width: 24)
                
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                
                Spacer()
                
                // Orange Radio Button (Screenshot 5)
                ZStack {
                    Circle()
                        .stroke(selectedPaymentMethod == method ? AppColor.primary : AppColor.textMuted, lineWidth: 1.5)
                        .frame(width: 20, height: 20)
                    
                    if selectedPaymentMethod == method {
                        Circle()
                            .fill(AppColor.primary)
                            .frame(width: 10, height: 10)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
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
            
            HStack {
                Text(tr("delivery_fee"))
                    .font(.system(size: 14))
                    .foregroundColor(AppColor.textPrimary)
                Spacer()
                Text(formatTenge(cartManager.deliveryFee))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColor.textPrimary)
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
    
    // MARK: - Handle Place Order
    private func handlePlaceOrder() {
        isSubmitting = true
        Task {
            let order = try? await apiClient.placeOrder(
                restaurantId: cartManager.activeRestaurantId,
                restaurantName: cartManager.activeRestaurantName,
                items: cartManager.items,
                subtotal: cartManager.subtotal,
                deliveryFee: cartManager.deliveryFee,
                discount: cartManager.discount,
                total: cartManager.total,
                deliveryAddress: locationManager.selectedAddress,
                paymentMethod: selectedPaymentMethod
            )
            
            await MainActor.run {
                self.isSubmitting = false
                let est = localizationManager.currentLanguage == .en ? "35 - 40 min" : "35 - 40 мин"
                if let order {
                    self.confirmedOrder = order
                } else {
                    self.confirmedOrder = PlacedOrder(
                        id: "#\(Int.random(in: 100000...999999))",
                        restaurantName: cartManager.activeRestaurantName,
                        itemsCount: cartManager.totalItemCount,
                        subtotal: cartManager.subtotal,
                        deliveryFee: cartManager.deliveryFee,
                        discount: cartManager.discount,
                        total: cartManager.total,
                        address: locationManager.selectedAddress,
                        paymentMethod: selectedPaymentMethod.title,
                        orderType: "Delivery",
                        status: "Confirmed",
                        createdAt: Date(),
                        estimatedDeliveryTime: est
                    )
                }
            }
        }
    }
    
    // MARK: - Address Picker
    private var addressSelectionSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("saved_addresses"))
                .font(.system(size: 18, weight: .bold))
                .padding(.top, 20)
            
            ForEach(locationManager.savedAddresses, id: \.address) { item in
                Button(action: {
                    locationManager.selectAddress(label: item.label, address: item.address)
                    showAddressPicker = false
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: item.label == "Home" ? "house.fill" : "briefcase.fill")
                            .foregroundColor(AppColor.primary)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.label)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColor.textPrimary)
                            Text(item.address)
                                .font(.system(size: 13))
                                .foregroundColor(AppColor.textSecondary)
                        }
                        
                        Spacer()
                        
                        if locationManager.selectedAddress == item.address {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(AppColor.primary)
                        }
                    }
                    .padding()
                    .background(AppColor.cardBackground)
                    .cornerRadius(12)
                    .cardShadow()
                }
            }
            Spacer()
        }
        .padding()
        .presentationDetents([.fraction(0.35)])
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
                        Text(tr("estimated_arrival"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text("🔥 \(order.estimatedDeliveryTime)")
                            .fontWeight(.semibold)
                            .foregroundColor(AppColor.primary)
                    }
                    HStack {
                        Text(tr("delivery_address"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.address)
                            .font(.system(size: 13))
                            .lineLimit(1)
                    }
                    HStack {
                        Text(tr("payment_method"))
                            .foregroundColor(AppColor.textSecondary)
                        Spacer()
                        Text(order.paymentMethod)
                            .fontWeight(.medium)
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
