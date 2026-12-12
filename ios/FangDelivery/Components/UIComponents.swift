import SwiftUI
import CoreLocation

// MARK: - Search Bar Component (matching Screenshot 1 & 2)
struct SearchBarView: View {
    @Binding var text: String
    var placeholder: String = "Search restaurants & food..."
    var onCommit: (() -> Void)? = nil
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(AppColor.textSecondary)
            
            TextField(placeholder, text: $text, onCommit: {
                onCommit?()
            })
            .font(.system(size: 15))
            .foregroundColor(AppColor.textPrimary)
            
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(AppColor.cardBackground)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.02), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Checkout Step Progress View (matching Screenshot 5)
struct StepProgressView: View {
    let currentStep: Int // 1, 2, or 3
    
    var body: some View {
        HStack(spacing: 8) {
            stepItem(number: 1, title: "Delivery", isActive: currentStep == 1, isCompleted: currentStep > 1)
            
            dashLine(isPassed: currentStep >= 2)
            
            stepItem(number: 2, title: "Payment", isActive: currentStep == 2, isCompleted: currentStep > 2)
            
            dashLine(isPassed: currentStep >= 3)
            
            stepItem(number: 3, title: "Review", isActive: currentStep == 3, isCompleted: false)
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
}

// MARK: - Cart Stepper Control (matching Screenshot 4)
struct QuantityStepper: View {
    let quantity: Int
    var onIncrement: () -> Void
    var onDecrement: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Button(action: onDecrement) {
                Text("–")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(AppColor.textSecondary)
                    .frame(width: 22, height: 22)
            }
            
            Text("\(quantity)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(AppColor.textPrimary)
                .frame(minWidth: 16)
            
            Button(action: onIncrement) {
                Text("+")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(AppColor.primary)
                    .frame(width: 22, height: 22)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.white)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Restaurant Official Logo & Food Image Component (matching Screenshot 1, 2, 3)
struct FoodVisualView: View {
    let type: String
    var size: CGFloat = 76
    
    var body: some View {
        ZStack {
            if CatalogImage.isLogo(type) {
                // Official Brand Storefront Card (dark glossy background with real brand logo)
                ZStack {
                    RoundedRectangle(cornerRadius: 15)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#1F1D1C"), Color(hex: "#0F0E0D")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    
                    if CatalogImage.exists(type) {
                        CatalogImage(source: type, contentMode: .fit)
                            .padding(10)
                            .shadow(color: Color.white.opacity(0.05), radius: 2)
                    } else {
                        Image(systemName: "fork.knife")
                            .font(.system(size: 24))
                            .foregroundColor(.white)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 15)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
            } else {
                // Food Dish Photo
                if CatalogImage.exists(type) {
                    CatalogImage(source: type)
                        .frame(width: size, height: size)
                        .clipped()
                } else {
                    fallbackView
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .shadow(color: Color.black.opacity(0.06), radius: 4, x: 0, y: 2)
    }
    
    @ViewBuilder
    private var fallbackView: some View {
        ZStack {
            Color(hex: "#1A1412")
            Image(systemName: "fork.knife")
                .font(.system(size: size * 0.35))
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

// MARK: - Address Picker Sheet (select / add / edit / delete)
struct AddressPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var locationManager = LocationManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var editingAddress: SavedAddress? = nil
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(locationManager.savedAddresses) { item in
                        addressRow(item)
                    }
                    
                    Button(action: {
                        editingAddress = SavedAddress(label: "", address: "")
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 18))
                            Text(tr("add_address"))
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(AppColor.primary)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(AppColor.primaryLight)
                        .cornerRadius(12)
                    }
                }
                .padding()
            }
            .background(AppColor.background)
            .navigationTitle(tr("saved_addresses"))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editingAddress) { item in
                AddressEditorView(address: item, isNew: !locationManager.savedAddresses.contains { $0.id == item.id })
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    private func iconName(for label: String) -> String {
        let lower = label.lowercased()
        if ["дом", "үй", "home"].contains(where: { lower.contains($0) }) { return "house.fill" }
        if ["работа", "жұмыс", "work", "офис", "office"].contains(where: { lower.contains($0) }) { return "briefcase.fill" }
        return "mappin.circle.fill"
    }
    
    private func addressRow(_ item: SavedAddress) -> some View {
        HStack(spacing: 14) {
            Button(action: {
                locationManager.select(item)
                dismiss()
            }) {
                HStack(spacing: 14) {
                    Image(systemName: iconName(for: item.label))
                        .foregroundColor(AppColor.primary)
                        .frame(width: 22)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.label.isEmpty ? tr("address_field") : item.label)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                        Text(item.address)
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    
                    Spacer()
                    
                    if locationManager.selectedId == item.id {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(AppColor.primary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            
            Button(action: { editingAddress = item }) {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppColor.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(AppColor.searchBarBg)
                    .clipShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding()
        .background(AppColor.cardBackground)
        .cornerRadius(12)
        .cardShadow()
    }
}

// MARK: - Address Editor
struct AddressEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var locationManager = LocationManager.shared
    @State var address: SavedAddress
    let isNew: Bool
    @State private var showMap = false
    /// Text that came from the map; coordinates are kept while the text still contains it
    @State private var pickedText: String? = nil
    
    private var canSave: Bool {
        !address.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button(action: { showMap = true }) {
                        HStack(spacing: 12) {
                            Image(systemName: "map.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(AppColor.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tr("choose_on_map"))
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(AppColor.textPrimary)
                                Text(address.latitude != nil ? tr("point_on_map_selected") : tr("choose_on_map_sub"))
                                    .font(.system(size: 12))
                                    .foregroundColor(address.latitude != nil ? AppColor.discountGreen : AppColor.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(AppColor.textMuted)
                        }
                    }
                }
                Section(tr("address_name")) {
                    TextField(tr("address_name_placeholder"), text: $address.label)
                }
                Section(tr("address_field")) {
                    TextField(tr("address_field_placeholder"), text: $address.address, axis: .vertical)
                        .lineLimit(2...4)
                }
                if !isNew && locationManager.savedAddresses.count > 1 {
                    Section {
                        Button(role: .destructive) {
                            locationManager.delete(address)
                            dismiss()
                        } label: {
                            Text(tr("delete_address"))
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .navigationTitle(isNew ? tr("new_address") : tr("edit_address"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("save")) {
                        address.label = address.label.trimmingCharacters(in: .whitespacesAndNewlines)
                        address.address = address.address.trimmingCharacters(in: .whitespacesAndNewlines)
                        // Typed a completely different address after picking on the map: coordinates no longer match
                        if let pickedText, !address.address.contains(pickedText) {
                            address.latitude = nil
                            address.longitude = nil
                        }
                        locationManager.save(address)
                        dismiss()
                    }
                    .disabled(!canSave)
                    .tint(AppColor.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .fullScreenCover(isPresented: $showMap) {
            MapAddressPicker(initialCoordinate: address.latitude.flatMap { lat in
                address.longitude.map { CLLocationCoordinate2D(latitude: lat, longitude: $0) }
            }) { picked in
                address.address = picked.address
                address.latitude = picked.coordinate.latitude
                address.longitude = picked.coordinate.longitude
                pickedText = picked.address
            }
        }
    }
}

// MARK: - Order Type Toggle (Delivery / Pickup)
struct OrderTypeToggle: View {
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    /// The venue being ordered from; delivery is unavailable when it has no couriers of its own
    var restaurant: Restaurant? = nil
    @Namespace private var pill
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(OrderType.allCases) { type in
                let isSelected = cartManager.orderType == type
                let unavailable = type == .delivery && restaurant?.canDeliver == false
                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        cartManager.orderType = type
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: type.iconName)
                            .font(.system(size: 13, weight: .semibold))
                        Text(type.title)
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(isSelected ? .white : AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(AppColor.primary)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                                    .shadow(color: AppColor.primary.opacity(0.3), radius: 6, x: 0, y: 3)
                            }
                        }
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(unavailable)
                .opacity(unavailable ? 0.4 : 1)
            }
        }
        .padding(4)
        .background(AppColor.searchBarBg)
        .clipShape(Capsule())
    }
}
