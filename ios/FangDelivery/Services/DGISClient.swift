import Foundation
import CoreLocation

// MARK: - 2GIS Catalog API 3.0 (geocoding + address suggestions)
/// The key comes from Info.plist (`DGISAPIKey` ← `DGIS_API_KEY` in Config/Secrets.xcconfig).
/// When the key is missing or 2GIS fails, callers fall back to Apple geocoding.
final class DGISClient {
    static let shared = DGISClient()

    struct Place: Identifiable, Hashable {
        var id: String { "\(title)|\(coordinate.latitude),\(coordinate.longitude)" }
        let title: String
        let subtitle: String
        let coordinate: CLLocationCoordinate2D

        static func == (l: Place, r: Place) -> Bool { l.id == r.id }
        func hash(into h: inout Hasher) { h.combine(id) }
    }

    private let base = URL(string: "https://catalog.api.2gis.com/3.0")!
    private let key: String?
    private let session: URLSession
    private var reverseCache: [String: String] = [:]
    private var searchCache: [String: [Place]] = [:]
    private let lock = NSLock()

    var isEnabled: Bool { key != nil }

    private init() {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "DGISAPIKey") as? String)?
            .trimmingCharacters(in: .whitespaces)
        key = (raw?.isEmpty == false && raw?.hasPrefix("$(") == false) ? raw : nil
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6
        session = URLSession(configuration: config)
    }

    private var locale: String {
        LocalizationManager.shared.currentLanguage == .en ? "en_KZ" : "ru_KZ"
    }

    /// Address of the nearest building/street: "Алматы, проспект Достык, 148"
    func reverse(_ c: CLLocationCoordinate2D) async -> String? {
        let ck = String(format: "%.5f,%.5f|%@", c.latitude, c.longitude, locale)
        if let cached = cached(reverseCache, ck) { return cached }
        guard let items = await items(path: "items/geocode", query: [
            "lat": "\(c.latitude)", "lon": "\(c.longitude)",
            "type": "building,street", "radius": "150",
            "fields": "items.point,items.full_name,items.address"
        ]), let first = items.first else { return nil }
        let result = (first["full_name"] as? String) ?? (first["address_name"] as? String) ?? (first["name"] as? String)
        if let result { store(&reverseCache, ck, result) }
        return result
    }

    /// Coordinate of a text address
    func geocode(_ address: String) async -> CLLocationCoordinate2D? {
        guard let items = await items(path: "items/geocode", query: [
            "q": address, "fields": "items.point"
        ]) else { return nil }
        return items.lazy.compactMap(Self.point).first
    }

    /// Address / place suggestions near `near`
    func search(_ text: String, near: CLLocationCoordinate2D?) async -> [Place] {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        let ck = "\(q.lowercased())|\(locale)"
        if let cached = cached(searchCache, ck) { return cached }

        var query = ["q": q, "fields": "items.point,items.full_name", "page_size": "10"]
        if let near { query["location"] = "\(near.longitude),\(near.latitude)" }
        var places = (await items(path: "suggests", query: query) ?? []).compactMap(Self.place)
        if places.isEmpty {
            // Suggests often miss "street + house number": try the geocoder
            query.removeValue(forKey: "page_size")
            places = (await items(path: "items/geocode", query: query) ?? []).compactMap(Self.place)
        }
        if !places.isEmpty { store(&searchCache, ck, places) }
        return places
    }

    // MARK: - Networking
    private func items(path: String, query: [String: String]) async -> [[String: Any]]? {
        guard let key else { return nil }
        var comps = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            + [URLQueryItem(name: "locale", value: locale), URLQueryItem(name: "key", value: key)]
        guard let url = comps.url,
              let (data, _) = try? await session.data(from: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let meta = json["meta"] as? [String: Any],
              (meta["code"] as? Int) == 200,
              let result = json["result"] as? [String: Any] else { return nil }
        return result["items"] as? [[String: Any]]
    }

    private static func point(_ item: [String: Any]) -> CLLocationCoordinate2D? {
        guard let p = item["point"] as? [String: Any],
              let lat = p["lat"] as? Double, let lon = p["lon"] as? Double else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private static func place(_ item: [String: Any]) -> Place? {
        guard let coordinate = point(item) else { return nil }
        let name = item["name"] as? String
        let full = item["full_name"] as? String
        guard let title = full ?? name else { return nil }
        let subtitle = (item["subtype_name"] as? String) ?? (name != title ? name ?? "" : "")
        return Place(title: title, subtitle: subtitle, coordinate: coordinate)
    }

    // MARK: - Cache
    private func cached<T>(_ dict: [String: T], _ key: String) -> T? {
        lock.lock(); defer { lock.unlock() }
        return dict[key]
    }

    private func store<T>(_ dict: inout [String: T], _ key: String, _ value: T) {
        lock.lock(); defer { lock.unlock() }
        if dict.count > 2000 { dict.removeAll() }
        dict[key] = value
    }
}
