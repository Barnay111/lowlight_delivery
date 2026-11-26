import SwiftUI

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
            if type.hasPrefix("logo_") {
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
                    
                    if UIImage(named: type) != nil {
                        Image(type)
                            .resizable()
                            .scaledToFit()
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
                if UIImage(named: type) != nil {
                    Image(type)
                        .resizable()
                        .scaledToFill()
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
            Text("🍔").font(.system(size: size * 0.5))
        }
    }
}
