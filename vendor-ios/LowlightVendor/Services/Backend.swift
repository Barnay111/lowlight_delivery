import Foundation

/// Everything the vendor app needs from a server. Two implementations:
/// `LiveBackend` talks to the Lowlight backend (`/api/v1/staff/...`),
/// `DemoBackend` keeps a sample venue in memory so the app can be shown without a server.
protocol VendorBackend: AnyObject, Sendable {
    func venue() async throws -> Venue
    func setOpen(_ open: Bool) async throws -> Venue
    /// Turn delivery by the venue's own couriers on or off.
    func setOwnCouriers(_ own: Bool) async throws -> Venue
    func todayStats() async throws -> TodayStats

    func orders() async throws -> [Order]
    func setStatus(orderId: String, status: OrderStatus) async throws -> Order

    func categories() async throws -> [MenuCategory]
    func createCategory(_ body: CategoryUpsert) async throws -> MenuCategory
    func updateCategory(id: String, _ body: CategoryUpsert) async throws -> MenuCategory
    func deleteCategory(id: String) async throws

    func menuItems() async throws -> [MenuItem]
    func createItem(_ body: MenuItemUpsert) async throws -> MenuItem
    func updateItem(id: String, _ body: MenuItemUpsert) async throws -> MenuItem
    func deleteItem(id: String) async throws

    /// Tables of the hall, each with its own QR code that opens the menu for that table.
    func tables() async throws -> [DiningTable]
    func createTable(_ body: TableUpsert) async throws -> DiningTable
    func updateTable(id: String, _ body: TableUpsert) async throws -> DiningTable
    func deleteTable(id: String) async throws
    /// New QR code for the table; the old printed one stops working.
    func rotateTableQR(id: String) async throws -> DiningTable

    /// Orders pushed by the server as they arrive or change (new_order / order_updated).
    func events() -> AsyncStream<Order>

    func logout() async
}

enum BackendError: LocalizedError {
    case unauthorized
    case notAVenue
    case server(Int, String?)
    case offline

    var errorDescription: String? {
        switch self {
        case .unauthorized: return "Сессия истекла. Войдите снова."
        case .notAVenue: return "Этот аккаунт не привязан к заведению."
        case .server(let code, let message): return message ?? "Ошибка сервера (\(code))"
        case .offline: return "Нет связи с сервером."
        }
    }
}

enum JSON {
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            if let seconds = try? c.decode(Double.self) { return Date(timeIntervalSince1970: seconds) }
            let s = try c.decode(String.self)
            if let date = withFraction.date(from: s) ?? plain.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad date \(s)")
        }
        return d
    }()

    static let encoder = JSONEncoder()
}
