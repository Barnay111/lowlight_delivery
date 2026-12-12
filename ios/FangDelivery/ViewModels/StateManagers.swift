import CoreLocation
import Foundation
import Combine

final class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()
    
    @Published var favoriteRestaurantIds: Set<String> = ["rest_bk"]
    
    func toggleFavorite(restaurantId: String) {
        if favoriteRestaurantIds.contains(restaurantId) {
            favoriteRestaurantIds.remove(restaurantId)
        } else {
            favoriteRestaurantIds.insert(restaurantId)
        }
    }
    
    func isFavorite(restaurantId: String) -> Bool {
        favoriteRestaurantIds.contains(restaurantId)
    }
}

struct SavedAddress: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var label: String
    var address: String
    /// Exact point chosen on the map (nil when typed by hand)
    var latitude: Double? = nil
    var longitude: Double? = nil
}

final class LocationManager: ObservableObject {
    static let shared = LocationManager()
    
    private let addressesKey = "saved_addresses_v1"
    private let selectedKey = "selected_address_id_v1"
    
    @Published var savedAddresses: [SavedAddress] {
        didSet { persist() }
    }
    @Published var selectedId: UUID? {
        didSet { persist() }
    }
    
    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: addressesKey),
           let decoded = try? JSONDecoder().decode([SavedAddress].self, from: data),
           !decoded.isEmpty {
            savedAddresses = decoded
        } else {
            savedAddresses = [
                SavedAddress(label: "Дом", address: "Алматы, пр. Достык, 148"),
                SavedAddress(label: "Работа", address: "Алматы, пр. Аль-Фараби, 77/7"),
                SavedAddress(label: "Другое", address: "Алматы, ул. Розыбакиева, 247")
            ]
        }
        if let idString = defaults.string(forKey: selectedKey), let id = UUID(uuidString: idString) {
            selectedId = id
        } else {
            selectedId = nil
        }
        if selected == nil { selectedId = savedAddresses.first?.id }
    }
    
    var selected: SavedAddress? {
        savedAddresses.first { $0.id == selectedId }
    }
    
    var selectedAddress: String { selected?.address ?? "" }
    var label: String { selected?.label ?? "" }
    
    /// Header text: street part without the city, e.g. "пр. Достык, 148"
    var shortDisplay: String {
        guard let address = selected?.address else { return tr("add_address") }
        let parts = address.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count > 1 { return parts.dropFirst().joined(separator: ", ") }
        return address
    }
    
    func select(_ item: SavedAddress) {
        selectedId = item.id
    }
    
    func save(_ item: SavedAddress) {
        if let lat = item.latitude, let lon = item.longitude {
            DeliveryPricingService.shared.rememberCoordinate(
                CLLocationCoordinate2D(latitude: lat, longitude: lon),
                for: item.address
            )
        }
        if let index = savedAddresses.firstIndex(where: { $0.id == item.id }) {
            savedAddresses[index] = item
        } else {
            savedAddresses.append(item)
            selectedId = item.id
        }
    }
    
    func delete(_ item: SavedAddress) {
        savedAddresses.removeAll { $0.id == item.id }
        if selectedId == item.id { selectedId = savedAddresses.first?.id }
    }
    
    private func persist() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(savedAddresses) {
            defaults.set(data, forKey: addressesKey)
        }
        defaults.set(selectedId?.uuidString, forKey: selectedKey)
    }
}

// MARK: - User Profile (persisted locally)
struct UserProfile: Codable, Equatable {
    var name: String
    var phone: String
    var email: String

    static let empty = UserProfile(name: "", phone: "", email: "")
}

final class UserProfileManager: ObservableObject {
    static let shared = UserProfileManager()
    private let storageKey = "user_profile_v1"

    @Published private(set) var profile: UserProfile

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(UserProfile.self, from: data) {
            profile = saved
        } else {
            profile = .empty
        }
    }

    func update(_ newProfile: UserProfile) {
        profile = UserProfile(
            name: newProfile.name.trimmingCharacters(in: .whitespacesAndNewlines),
            phone: newProfile.phone.trimmingCharacters(in: .whitespacesAndNewlines),
            email: newProfile.email.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Venue bonuses
/// The client's bonus balance at every venue. Bonuses earned at a venue are spent only there.
///
/// The backend is the source of truth (GET /loyalty/balances). Orders the backend never accepted
/// (offline / demo checkout) go to a local ledger kept under the same rules, and are added on top.
/// An order lives either on the server or in the local ledger, so nothing is counted twice.
@MainActor
final class LoyaltyManager: ObservableObject {
    static let shared = LoyaltyManager()

    /// One movement in the local ledger: + accrual, − redemption
    struct LocalEntry: Codable, Hashable {
        let venueKey: String
        let venueName: String
        let orderId: String
        let amount: Double
        /// Order time; any order at the venue restarts the expiry countdown
        let orderedAt: Date
        /// Accruals count only after delivery
        let effectiveAt: Date
        /// Venue rules at the time of the order, so the balance stays usable if the venue pauses its program
        let maxRedeemPercent: Double
        let inactivityExpiryDays: Int
    }

    /// One venue in "Мои бонусы"
    struct VenueBalance: Identifiable, Hashable {
        var id: String { venueKey }
        let venueKey: String
        let name: String
        let balance: Double
        let pending: Double
        let expiresAt: Date?
        let accrualPercent: Double?
        let maxRedeemPercent: Double?
    }

    /// Local mock order status turns "delivered" after an hour (see OrderRecord.isFinished)
    static let localDeliveryDelay: TimeInterval = 60 * 60

    @Published private(set) var server: [String: LoyaltyBalance] = [:]
    @Published private(set) var local: [LocalEntry] = []
    private let storageKey = "loyalty_ledger_v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([LocalEntry].self, from: data) {
            local = saved
        }
    }

    // MARK: Balances

    /// Spendable balance at the venue right now
    func balance(for venueKey: String, now: Date = Date()) -> Double {
        max(0, (server[venueKey]?.balance ?? 0) + localBalance(venueKey, now: now))
    }

    /// Bonuses from local orders not delivered yet
    func pending(for venueKey: String, now: Date = Date()) -> Double {
        local.filter { $0.venueKey == venueKey && $0.amount > 0 && $0.effectiveAt > now }
            .reduce(0) { $0 + $1.amount }
    }

    var totalBalance: Double {
        venueKeys.reduce(0) { $0 + balance(for: $1) }
    }

    /// Venues where the client has a balance or bonuses on the way, biggest first
    var venues: [VenueBalance] {
        let now = Date()
        return venueKeys.compactMap { key -> VenueBalance? in
            let bal = balance(for: key, now: now)
            let pend = pending(for: key, now: now)
            guard bal > 0 || pend > 0 else { return nil }
            let rules = CatalogStore.shared.restaurant(id: key)?.loyalty
            let s = server[key]
            return VenueBalance(
                venueKey: key,
                name: CatalogStore.shared.restaurant(id: key)?.name ?? s?.restaurantName
                    ?? local.last { $0.venueKey == key }?.venueName ?? key,
                balance: bal,
                pending: pend,
                expiresAt: expiresAt(key),
                accrualPercent: rules?.accrualPercent ?? s?.accrualPercent,
                maxRedeemPercent: maxRedeemPercent(key)
            )
        }
        .sorted { $0.balance + $0.pending > $1.balance + $1.pending }
    }

    /// Most the client can pay with bonuses on this order: limited by the balance and the venue's cap
    func maxRedeemable(restaurant: Restaurant, itemsTotal: Double) -> Double {
        guard let percent = maxRedeemPercent(restaurant.id) else { return 0 }
        return min(balance(for: restaurant.id), (itemsTotal * percent / 100).rounded(.down))
    }

    // MARK: Server

    func refresh() async {
        guard let token = Keychain.get("access_token"),
              let url = URL(string: "\(APIClient.shared.baseURL)/loyalty/balances") else { return }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let rows = try? JSONDecoder().decode([LoyaltyBalance].self, from: data) else { return }
        server = Dictionary(rows.map { ($0.venueKey ?? $0.restaurantId, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Signed out: server balances belong to the previous account
    func reset() {
        server = [:]
    }

    // MARK: Offline orders

    /// Order the backend did not take: spend now, credit after (mock) delivery
    func recordOfflineOrder(orderId: String, restaurant: Restaurant, itemsTotal: Double, bonusSpent: Double) {
        let rules = restaurant.loyalty
        let maxPercent = maxRedeemPercent(restaurant.id) ?? 0
        let expiryDays = rules?.inactivityExpiryDays ?? lastRules(restaurant.id)?.inactivityExpiryDays ?? 180
        let now = Date()
        func entry(_ amount: Double, effectiveAt: Date) -> LocalEntry {
            LocalEntry(venueKey: restaurant.id, venueName: restaurant.name, orderId: orderId, amount: amount,
                       orderedAt: now, effectiveAt: effectiveAt, maxRedeemPercent: maxPercent,
                       inactivityExpiryDays: expiryDays)
        }
        if bonusSpent > 0 {
            local.append(entry(-bonusSpent, effectiveAt: now))
        }
        if let rules {
            let earned = rules.bonusToEarn(itemsTotal: itemsTotal, bonusSpent: bonusSpent)
            if earned > 0 {
                local.append(entry(earned, effectiveAt: now.addingTimeInterval(Self.localDeliveryDelay)))
            }
        }
        persist()
    }

    // MARK: Internals

    private var venueKeys: [String] {
        Array(Set(server.keys).union(local.map(\.venueKey)))
    }

    private func lastRules(_ key: String) -> LocalEntry? {
        local.last { $0.venueKey == key }
    }

    /// Current rules, else the server's, else the last ones seen locally (venue paused its program)
    private func maxRedeemPercent(_ key: String) -> Double? {
        CatalogStore.shared.restaurant(id: key)?.loyalty?.maxRedeemPercent
            ?? server[key]?.maxRedeemPercent
            ?? lastRules(key)?.maxRedeemPercent
    }

    private func localBalance(_ key: String, now: Date) -> Double {
        let entries = local.filter { $0.venueKey == key }
        guard let expiry = localExpiry(entries), expiry > now else { return 0 }
        return entries.filter { $0.effectiveAt <= now }.reduce(0) { $0 + $1.amount }
    }

    private func localExpiry(_ entries: [LocalEntry]) -> Date? {
        guard let last = entries.max(by: { $0.orderedAt < $1.orderedAt }) else { return nil }
        let days = CatalogStore.shared.restaurant(id: last.venueKey)?.loyalty?.inactivityExpiryDays ?? last.inactivityExpiryDays
        return last.orderedAt.addingTimeInterval(TimeInterval(days) * 86_400)
    }

    private func expiresAt(_ key: String) -> Date? {
        let serverDate = server[key]?.expiresAt.flatMap(Self.parseDate)
        let localDate = localExpiry(local.filter { $0.venueKey == key })
        return [serverDate, localDate].compactMap { $0 }.max()
    }

    private static func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(local) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
