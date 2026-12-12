import Foundation
import SwiftUI
import CoreLocation
import MapKit

// MARK: - Quote (priced by the server: POST /api/v1/delivery/quote)
/// Delivery price for the current basket, aggregator style: distance tariff, cheaper for a bigger
/// basket (free from the venue's threshold), a small-basket surcharge and a high-demand multiplier.
/// The server prices the order the same way when it is placed.
struct DeliveryQuote: Equatable {
    let distanceKm: Double?
    let distanceEstimated: Bool
    let fee: Double
    var smallOrderFee: Double = 0
    var smallOrderThreshold: Double = 0
    var surge: Bool = false
    /// Add this much to the basket to get the next, cheaper delivery step
    var addForNextStep: Double? = nil
    var nextStepFee: Double? = nil

    var distanceDisplay: String? {
        guard let distanceKm, !distanceEstimated else { return nil }
        let value = String(format: "%.1f", distanceKm)
            .replacingOccurrences(of: ".", with: LocalizationManager.shared.currentLanguage == .en ? "." : ",")
        return LocalizationManager.shared.currentLanguage == .en ? "\(value) km" : "\(value) км"
    }
}

enum DeliveryQuoteState: Equatable {
    case loading
    case ready(DeliveryQuote)
    case outOfZone(distanceKm: Double)
    case failed

    var fee: Double? {
        if case .ready(let quote) = self { return quote.fee }
        return nil
    }

    var quote: DeliveryQuote? {
        if case .ready(let quote) = self { return quote }
        return nil
    }
}

// MARK: - Pricing Service
/// Asks the server for the delivery price from the venue to the client's address (geocoded via 2GIS,
/// or the exact point picked on the map) for the current basket.
final class DeliveryPricingService: ObservableObject {
    static let shared = DeliveryPricingService()

    @Published private(set) var states: [String: DeliveryQuoteState] = [:]
    /// Last ready quote per venue+address, shown while a new basket is being priced (no flicker)
    private var lastReady: [String: DeliveryQuote] = [:]

    private var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    private let geocodeCacheKey = "geocode_cache_v1"

    private init() {
        if let saved = UserDefaults.standard.dictionary(forKey: geocodeCacheKey) as? [String: [Double]] {
            for (address, pair) in saved where pair.count == 2 {
                geocodeCache[address] = CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
            }
        }
    }

    private func key(_ restaurantId: String, _ address: String, _ subtotal: Double) -> String {
        "\(restaurantId)|\(address)|\(Int(subtotal.rounded()))"
    }

    func state(restaurantId: String, address: String, subtotal: Double = 0) -> DeliveryQuoteState? {
        states[key(restaurantId, address, subtotal)]
    }

    /// Coordinate the address was geocoded to (or picked on the map); sent with the order.
    func knownCoordinate(for address: String) -> CLLocationCoordinate2D? {
        geocodeCache[address]
    }

    /// Starts pricing this basket if there is no quote yet (or the previous one failed).
    @MainActor
    func requestQuote(restaurantId: String, address: String, subtotal: Double = 0) {
        let k = key(restaurantId, address, subtotal)
        if let existing = states[k], existing != .failed { return }
        guard !address.isEmpty else {
            states[k] = .failed
            return
        }
        let place = "\(restaurantId)|\(address)"
        states[k] = lastReady[place].map { .ready($0) } ?? .loading
        let restaurant = CatalogStore.shared.restaurants.first { $0.id == restaurantId }
        let cafeId = restaurant?.backendId ?? restaurantId
        let fallbackFee = restaurant?.deliveryFee ?? 600
        let base = APIClient.shared.baseURL
        Task {
            let point = await coordinate(for: address)
            let result = await fetch(base: base, cafeId: cafeId, subtotal: subtotal, point: point)
                ?? .ready(DeliveryQuote(distanceKm: nil, distanceEstimated: true, fee: fallbackFee)) // server unreachable
            await MainActor.run {
                self.states[k] = result
                if case .ready(let quote) = result { self.lastReady[place] = quote }
            }
        }
    }

    private struct QuoteDTO: Decodable {
        let outOfZone: Bool
        let distanceKm: Double?
        let distanceEstimated: Bool
        let fee: Double?
        let smallOrderFee: Double?
        let smallOrderThreshold: Double?
        let surgeLabel: String?
        let addForNextStep: Double?
        let nextStepFee: Double?
    }

    private func fetch(base: String, cafeId: String, subtotal: Double, point: CLLocationCoordinate2D?) async -> DeliveryQuoteState? {
        guard let url = URL(string: "\(base)/delivery/quote") else { return nil }
        var body: [String: Any] = ["cafeId": cafeId, "itemsTotal": subtotal]
        if let point {
            body["latitude"] = point.latitude
            body["longitude"] = point.longitude
        }
        var request = URLRequest(url: url, timeoutInterval: 6)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let dto = try? JSONDecoder().decode(QuoteDTO.self, from: data) else { return nil }
        if dto.outOfZone { return .outOfZone(distanceKm: dto.distanceKm ?? 0) }
        guard let fee = dto.fee else { return .failed }
        return .ready(DeliveryQuote(
            distanceKm: dto.distanceKm, distanceEstimated: dto.distanceEstimated, fee: fee,
            smallOrderFee: dto.smallOrderFee ?? 0, smallOrderThreshold: dto.smallOrderThreshold ?? 0,
            surge: dto.surgeLabel != nil, addForNextStep: dto.addForNextStep, nextStepFee: dto.nextStepFee
        ))
    }

    /// Exact coordinate picked on the map: used instead of geocoding the text
    func rememberCoordinate(_ coordinate: CLLocationCoordinate2D, for address: String) {
        geocodeCache[address] = coordinate
        let serialized = geocodeCache.mapValues { [$0.latitude, $0.longitude] }
        UserDefaults.standard.set(serialized, forKey: geocodeCacheKey)
        // Drop old quotes for this address so they get recalculated
        states = states.filter { !$0.key.contains("|\(address)|") || $0.value == .loading }
        lastReady = lastReady.filter { !$0.key.hasSuffix("|\(address)") }
    }

    private func coordinate(for address: String) async -> CLLocationCoordinate2D? {
        if let cached = geocodeCache[address] { return cached }
        let query = address.localizedCaseInsensitiveContains("казахстан") ? address : "\(address), Казахстан"
        // 2GIS first (better coverage of Kazakhstan), Apple as a fallback
        var found = await DGISClient.shared.geocode(address)
        if found == nil {
            found = try? await CLGeocoder().geocodeAddressString(query).first?.location?.coordinate
        }
        guard let coordinate = found else { return nil }
        await MainActor.run {
            self.geocodeCache[address] = coordinate
            let serialized = self.geocodeCache.mapValues { [$0.latitude, $0.longitude] }
            UserDefaults.standard.set(serialized, forKey: self.geocodeCacheKey)
        }
        return coordinate
    }
}

// MARK: - Basket ladder / demand hints under the delivery price
struct DeliveryQuoteDetails: View {
    let quote: DeliveryQuote

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if quote.surge && quote.fee > 0 {
                Label(tr("surge_hint"), systemImage: "bolt.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColor.primary)
            }
            if let add = quote.addForNextStep, let next = quote.nextStepFee, add > 0 {
                Text(tr("next_step_hint")
                    .replacingOccurrences(of: "{amount}", with: formatTenge(add))
                    .replacingOccurrences(of: "{fee}", with: next <= 0 ? tr("delivery_free").lowercased() : formatTenge(next)))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.discountGreen)
            }
        }
    }
}

// MARK: - Fee value view (used in cart / checkout / restaurant)
struct DeliveryFeeValue: View {
    let state: DeliveryQuoteState?
    var font: Font = .system(size: 14, weight: .semibold)

    var body: some View {
        switch state {
        case .ready(let quote):
            Text(quote.fee <= 0 ? tr("delivery_free") : formatTenge(quote.fee))
                .font(font)
                .foregroundColor(AppColor.textPrimary)
        case .outOfZone:
            Text(tr("out_of_zone_short"))
                .font(font)
                .foregroundColor(AppColor.primary)
        case .failed:
            Text(tr("address_not_found_short"))
                .font(font)
                .foregroundColor(AppColor.primary)
        case .loading, .none:
            ProgressView()
                .scaleEffect(0.7)
        }
    }
}
