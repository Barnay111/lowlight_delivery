import Foundation
import SwiftUI
import CoreLocation
import MapKit

// MARK: - Tariff (taxi-style: pickup fare + price per km)
enum DeliveryTariff {
    /// Temporary flat price for every delivery. Set to `nil` to switch back
    /// to the taxi-style distance calculation below.
    static let flatFee: Double? = 600
    
    /// Fare for the first `includedKm` kilometers
    static let baseFare: Double = 400
    /// Kilometers already covered by the base fare
    static let includedKm: Double = 2
    /// Price for every kilometer after `includedKm`
    static let pricePerKm: Double = 100
    /// Final price is rounded up to this step
    static let roundingStep: Double = 10
    /// Addresses farther than this (by road) are outside the delivery zone
    static let maxDistanceKm: Double = 25

    static func fee(forDistanceKm km: Double) -> Double {
        let raw = baseFare + max(0, km - includedKm) * pricePerKm
        return (raw / roundingStep).rounded(.up) * roundingStep
    }
}

// MARK: - Quote
struct DeliveryQuote: Equatable {
    let distanceKm: Double?
    let fee: Double

    var distanceDisplay: String? {
        guard let distanceKm else { return nil }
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
}

// MARK: - Restaurant coordinates (geocoded from MockData addresses)
enum RestaurantLocations {
    static let coordinates: [String: CLLocationCoordinate2D] = [
        "rest_bk": .init(latitude: 43.261638, longitude: 76.954548),
        "rest_pizzahut": .init(latitude: 43.238545, longitude: 76.892267),
        "rest_dominos": .init(latitude: 43.254405, longitude: 76.887582),
        "rest_mcd": .init(latitude: 43.228651, longitude: 76.956928),
        "rest_kfc": .init(latitude: 43.251448, longitude: 76.945328),
        "rest_subway": .init(latitude: 43.260450, longitude: 76.952047),
        "rest_starbucks": .init(latitude: 43.244829, longitude: 76.933968),
        "rest_wendys": .init(latitude: 43.248534, longitude: 76.947551),
        "rest_tacobell": .init(latitude: 43.255012, longitude: 76.947066),
        "rest_papajohns": .init(latitude: 43.249663, longitude: 76.944656),
        "rest_shakeshack": .init(latitude: 43.250876, longitude: 76.940207),
        "rest_fiveguys": .init(latitude: 43.262419, longitude: 76.951012),
        "rest_chipotle": .init(latitude: 43.226669, longitude: 76.917869),
        "rest_dunkin": .init(latitude: 43.270773, longitude: 76.950826),
        "rest_krispykreme": .init(latitude: 43.248439, longitude: 76.926402),
        "rest_cinnabon": .init(latitude: 43.253288, longitude: 76.957318),
        "rest_baskin": .init(latitude: 43.244829, longitude: 76.933968),
        "rest_costa": .init(latitude: 43.246906, longitude: 76.953834),
        "rest_timhortons": .init(latitude: 43.240989, longitude: 76.894542),
        "rest_panda": .init(latitude: 51.098529, longitude: 71.428116),
        "rest_wingstop": .init(latitude: 43.249663, longitude: 76.944656),
        "rest_popeyes": .init(latitude: 51.169204, longitude: 71.441781),
        "rest_dodo": .init(latitude: 51.169844, longitude: 71.426060),
        "rest_hardees": .init(latitude: 51.134174, longitude: 71.429018),
        "rest_salambro": .init(latitude: 51.116096, longitude: 71.411904),
        "rest_bahandi": .init(latitude: 51.127610, longitude: 71.418803),
        "rest_degirmen": .init(latitude: 51.176198, longitude: 71.414161),
        "rest_lanzhou": .init(latitude: 51.153900, longitude: 71.454251),
        "rest_coffeeboom": .init(latitude: 51.131406, longitude: 71.426236),
        "rest_sushiwok": .init(latitude: 43.251817, longitude: 76.941892),
        "rest_paul": .init(latitude: 43.247065, longitude: 76.932379),
        "rest_woktowalk": .init(latitude: 43.252749, longitude: 76.940015),
        "rest_nandos": .init(latitude: 43.247345, longitude: 76.912263),
        "rest_marugame": .init(latitude: 43.236802, longitude: 76.922159),
        "rest_kchicken": .init(latitude: 43.261638, longitude: 76.954548),
        "rest_bapsang": .init(latitude: 43.238545, longitude: 76.892267)
    ]
}

// MARK: - Pricing Service
/// Calculates the delivery price from the restaurant to the customer's address,
/// like a taxi: road distance (Apple Maps route) × tariff.
final class DeliveryPricingService: ObservableObject {
    static let shared = DeliveryPricingService()

    @Published private(set) var states: [String: DeliveryQuoteState] = [:]

    private var geocodeCache: [String: CLLocationCoordinate2D] = [:]
    private let geocodeCacheKey = "geocode_cache_v1"

    private init() {
        if let saved = UserDefaults.standard.dictionary(forKey: geocodeCacheKey) as? [String: [Double]] {
            for (address, pair) in saved where pair.count == 2 {
                geocodeCache[address] = CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
            }
        }
    }

    private func key(_ restaurantId: String, _ address: String) -> String {
        "\(restaurantId)|\(address)"
    }

    func state(restaurantId: String, address: String) -> DeliveryQuoteState? {
        states[key(restaurantId, address)]
    }

    /// Starts calculating a quote if there is none yet (or the previous one failed).
    func requestQuote(restaurantId: String, address: String) {
        let k = key(restaurantId, address)
        if let flat = DeliveryTariff.flatFee {
            if states[k] == nil { states[k] = .ready(DeliveryQuote(distanceKm: nil, fee: flat)) }
            return
        }
        if let existing = states[k], existing != .failed { return }
        guard !address.isEmpty, let origin = RestaurantLocations.coordinates[restaurantId] else {
            states[k] = .failed
            return
        }
        states[k] = .loading
        Task {
            let result = await calculate(from: origin, toAddress: address)
            await MainActor.run { self.states[k] = result }
        }
    }

    private func calculate(from origin: CLLocationCoordinate2D, toAddress address: String) async -> DeliveryQuoteState {
        guard let destination = await coordinate(for: address) else { return .failed }

        let straightKm = CLLocation(latitude: origin.latitude, longitude: origin.longitude)
            .distance(from: CLLocation(latitude: destination.latitude, longitude: destination.longitude)) / 1000
        // Clearly another city: no need to build a route
        if straightKm > DeliveryTariff.maxDistanceKm {
            return .outOfZone(distanceKm: straightKm)
        }

        let km = await roadDistanceKm(from: origin, to: destination) ?? straightKm * 1.3
        if km > DeliveryTariff.maxDistanceKm {
            return .outOfZone(distanceKm: km)
        }
        return .ready(DeliveryQuote(distanceKm: km, fee: DeliveryTariff.fee(forDistanceKm: km)))
    }

    /// Exact coordinate picked on the map: used instead of geocoding the text
    func rememberCoordinate(_ coordinate: CLLocationCoordinate2D, for address: String) {
        geocodeCache[address] = coordinate
        let serialized = geocodeCache.mapValues { [$0.latitude, $0.longitude] }
        UserDefaults.standard.set(serialized, forKey: geocodeCacheKey)
        // Drop old quotes for this address so they get recalculated
        states = states.filter { !$0.key.hasSuffix("|\(address)") || $0.value == .loading }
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

    private func roadDistanceKm(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D) async -> Double? {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.transportType = .automobile
        guard let response = try? await MKDirections(request: request).calculate(),
              let route = response.routes.min(by: { $0.distance < $1.distance }) else {
            return nil
        }
        return route.distance / 1000
    }
}

// MARK: - Fee value view (used in cart / checkout / restaurant)
struct DeliveryFeeValue: View {
    let state: DeliveryQuoteState?
    var font: Font = .system(size: 14, weight: .semibold)

    var body: some View {
        switch state {
        case .ready(let quote):
            Text(formatTenge(quote.fee))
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
