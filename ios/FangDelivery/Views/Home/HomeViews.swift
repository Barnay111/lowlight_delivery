import SwiftUI

// MARK: - Special Offer Promo Banner (matching Screenshot 1)
struct PromoBannerView: View {
    var onOrderNow: () -> Void = {}
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // Gradient Background
            RoundedRectangle(cornerRadius: AppMetrics.cardRadius)
                .fill(AppColor.bannerGradient)
                .frame(height: 148)
            
            // Content
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("promo_discount"))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text(tr("promo_subtitle"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.95))
                    
                    Button(action: onOrderNow) {
                        Text(tr("order_now"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(AppColor.primary)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 9)
                            .background(Color.white)
                            .clipShape(Capsule())
                            .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
                    }
                }
                .padding(.leading, 20)
                
                Spacer()
                
                // Burger Photo from Unsplash
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 130, height: 130)
                    
                    if UIImage(named: "banner_burger") != nil {
                        Image("banner_burger")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 120, height: 120)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.4), lineWidth: 2)
                            )
                            .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)
                    } else {
                        Image(systemName: "takeoutbag.and.cup.and.straw.fill")
                            .font(.system(size: 56))
                            .foregroundColor(.white)
                    }
                }
                .padding(.trailing, 14)
            }
        }
        .frame(height: 148)
        .cardShadow()
    }
}

// MARK: - Category Item & Strip with Multilingual Names (matching Screenshot 1)
struct CategoriesView: View {
    let categories: [FoodCategory]
    @Binding var selectedCategoryId: String?
    var onSeeAll: () -> Void = {}
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Text(tr("categories"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                
                Spacer()
                
                Button(action: onSeeAll) {
                    Text(tr("see_all"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColor.primary)
                }
            }
            
            // Categories Horizontal List
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(categories) { category in
                        Button(action: {
                            if selectedCategoryId == category.id {
                                selectedCategoryId = nil
                            } else {
                                selectedCategoryId = category.id
                            }
                        }) {
                            VStack(spacing: 8) {
                                ZStack {
                                    if CatalogImage.exists(category.imageName) {
                                        CatalogImage(source: category.imageName)
                                            .frame(width: 60, height: 60)
                                            .clipShape(Circle())
                                            .overlay(
                                                Circle()
                                                    .stroke(selectedCategoryId == category.id ? AppColor.primary : Color.white, lineWidth: selectedCategoryId == category.id ? 2.5 : 1.5)
                                            )
                                            .shadow(color: Color.black.opacity(0.08), radius: 5, x: 0, y: 3)
                                    } else {
                                        Circle()
                                            .fill(AppColor.cardBackground)
                                            .frame(width: 60, height: 60)
                                            .overlay(
                                                Image(systemName: "fork.knife")
                                                    .font(.system(size: 22))
                                                    .foregroundColor(AppColor.primary)
                                            )
                                    }
                                }
                                
                                Text(category.name)
                                    .font(.system(size: 12, weight: selectedCategoryId == category.id ? .semibold : .medium))
                                    .foregroundColor(selectedCategoryId == category.id ? AppColor.primary : AppColor.textSecondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
            }
        }
    }
}

// MARK: - Restaurant Card Component with Official Brand Logos (matching Screenshot 1 & 2)
struct RestaurantCardView: View {
    let restaurant: Restaurant
    var onSelect: () -> Void
    @ObservedObject var favoritesManager = FavoritesManager.shared
    @ObservedObject var cartManager = CartManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                // Left thumbnail with official logo
                FoodVisualView(type: restaurant.imageUrl, size: 76)
                
                // Details
                VStack(alignment: .leading, spacing: 6) {
                    Text(restaurant.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppColor.textPrimary)
                        .lineLimit(1)
                    
                    if restaurant.reviewsCount > 0 || restaurant.loyalty != nil || restaurant.maxDiscountPercent != nil {
                        HStack(spacing: 8) {
                            if restaurant.reviewsCount > 0 {
                                HStack(spacing: 4) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(AppColor.ratingGold)
                                    
                                    Text(restaurant.formattedRating)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(AppColor.textPrimary)
                                }
                            }
                            if let rules = restaurant.loyalty, rules.accrualPercent > 0 {
                                // Venue's own bonus program: "+5%"
                                HStack(spacing: 3) {
                                    Image(systemName: "gift.fill")
                                        .font(.system(size: 9, weight: .semibold))
                                    Text("+\(RestaurantDetailScreen.percent(rules.accrualPercent))")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundColor(AppColor.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppColor.primary.opacity(0.1))
                                .clipShape(Capsule())
                            }
                            if let discount = restaurant.maxDiscountPercent {
                                // Biggest dish discount: "−22%"
                                Text("−\(discount)%")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color(hex: "#E53935"))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    
                    HStack(spacing: 5) {
                        Image(systemName: cartManager.orderType.iconName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(AppColor.textSecondary)
                        
                        Text(restaurant.timeDisplay(for: cartManager.orderType))
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                    }
                    
                    Text(restaurant.cuisineAndPriceDisplay)
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                // Favorite Heart Button
                VStack {
                    Button(action: {
                        favoritesManager.toggleFavorite(restaurantId: restaurant.id)
                    }) {
                        Image(systemName: favoritesManager.isFavorite(restaurantId: restaurant.id) ? "heart.fill" : "heart")
                            .font(.system(size: 18))
                            .foregroundColor(favoritesManager.isFavorite(restaurantId: restaurant.id) ? AppColor.primary : AppColor.textMuted)
                            .padding(6)
                    }
                    Spacer()
                }
            }
            .padding(12)
            .background(AppColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
            .cardShadow()
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Perk tile (bonuses / cashback / discounts)
struct PerkTile: View {
    let icon: String
    let color: Color
    let value: String
    let label: String
    var highlighted: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(highlighted ? AppColor.primary : color)
                .frame(width: 28, height: 28)
                .background(highlighted ? Color.white : color.opacity(0.12))
                .clipShape(Circle())
            Text(value)
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(highlighted ? .white : AppColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(highlighted ? .white.opacity(0.9) : AppColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background {
            if highlighted {
                LinearGradient(colors: [AppColor.primary, Color(hex: "#FF8A3D")], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                Color(hex: "#F7F8FA")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: highlighted ? AppColor.primary.opacity(0.25) : .clear, radius: 8, x: 0, y: 4)
    }
}
