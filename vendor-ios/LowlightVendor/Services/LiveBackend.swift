import Foundation
import Security

/// Talks to the Lowlight backend. Auth is the same JWT the customer app uses;
/// the backend only lets an account that owns a venue call `/staff/*` or open the kitchen socket.
final class LiveBackend: VendorBackend, @unchecked Sendable {
    /// iOS simulator reaches the Mac's Docker backend on localhost.
    static let defaultHost = "http://localhost:8081"

    let host: String
    private let tokens: TokenStore
    private let session: URLSession

    init(host: String = LiveBackend.defaultHost) {
        self.host = host
        self.tokens = TokenStore()
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: config)
    }

    var hasSavedSession: Bool { Keychain.get(TokenStore.refreshKey) != nil }

    // MARK: Auth

    private struct AuthResponse: Decodable {
        let accessToken: String
        let refreshToken: String
    }

    /// Signs in and checks that the account manages a venue.
    func login(email: String, password: String) async throws -> Venue {
        let body = try JSON.encoder.encode(["email": email, "password": password])
        let (data, status) = try await raw("POST", "/api/v1/auth/login", body: body, token: nil)
        guard (200..<300).contains(status) else {
            if (400..<500).contains(status) { throw BackendError.server(status, "Неверная почта или пароль") }
            throw BackendError.server(status, nil)
        }
        let auth = try JSON.decoder.decode(AuthResponse.self, from: data)
        await tokens.save(access: auth.accessToken, refresh: auth.refreshToken)
        do {
            return try await venue()
        } catch BackendError.server(403, _) {
            await tokens.clear()
            throw BackendError.notAVenue
        }
    }

    func logout() async {
        if let access = await tokens.access {
            _ = try? await raw("POST", "/api/v1/auth/logout", body: nil, token: access)
        }
        await tokens.clear()
    }

    // MARK: Venue

    func venue() async throws -> Venue { try await call("GET", "/api/v1/staff/restaurant") }

    func setOpen(_ open: Bool) async throws -> Venue {
        try await call("PATCH", "/api/v1/staff/restaurant/open", body: ["open": open])
    }

    func setOwnCouriers(_ own: Bool) async throws -> Venue {
        try await call("PATCH", "/api/v1/staff/restaurant/own-couriers", body: ["ownCouriers": own])
    }

    func todayStats() async throws -> TodayStats { try await call("GET", "/api/v1/staff/orders/analytics/today") }

    // MARK: Orders

    func orders() async throws -> [Order] { try await call("GET", "/api/v1/staff/orders") }

    func setStatus(orderId: String, status: OrderStatus) async throws -> Order {
        try await call("PATCH", "/api/v1/staff/orders/\(orderId)/status", body: ["status": status.rawValue])
    }

    // MARK: Menu

    func categories() async throws -> [MenuCategory] { try await call("GET", "/api/v1/staff/categories") }
    func createCategory(_ body: CategoryUpsert) async throws -> MenuCategory { try await call("POST", "/api/v1/staff/categories", body: body) }
    func updateCategory(id: String, _ body: CategoryUpsert) async throws -> MenuCategory { try await call("PUT", "/api/v1/staff/categories/\(id)", body: body) }
    func deleteCategory(id: String) async throws { try await callNoContent("DELETE", "/api/v1/staff/categories/\(id)") }

    func menuItems() async throws -> [MenuItem] { try await call("GET", "/api/v1/staff/menu-items") }
    func createItem(_ body: MenuItemUpsert) async throws -> MenuItem { try await call("POST", "/api/v1/staff/menu-items", body: body) }
    func updateItem(id: String, _ body: MenuItemUpsert) async throws -> MenuItem { try await call("PUT", "/api/v1/staff/menu-items/\(id)", body: body) }
    func deleteItem(id: String) async throws { try await callNoContent("DELETE", "/api/v1/staff/menu-items/\(id)") }

    // MARK: Tables

    func tables() async throws -> [DiningTable] { try await call("GET", "/api/v1/staff/tables") }
    func createTable(_ body: TableUpsert) async throws -> DiningTable { try await call("POST", "/api/v1/staff/tables", body: body) }
    func updateTable(id: String, _ body: TableUpsert) async throws -> DiningTable { try await call("PUT", "/api/v1/staff/tables/\(id)", body: body) }
    func deleteTable(id: String) async throws { try await callNoContent("DELETE", "/api/v1/staff/tables/\(id)") }
    func rotateTableQR(id: String) async throws -> DiningTable {
        try await call("POST", "/api/v1/staff/tables/\(id)/rotate-qr", body: Optional<String>.none)
    }

    // MARK: Realtime

    private struct SocketEvent: Decodable {
        let type: String
        let order: Order
    }

    /// Kitchen socket `/ws/staff/orders`. Reconnects every 5 s while the stream is being consumed.
    func events() -> AsyncStream<Order> {
        AsyncStream { continuation in
            let task = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self else { return }
                    await self.runSocket(continuation)
                    try? await Task.sleep(for: .seconds(5))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func runSocket(_ continuation: AsyncStream<Order>.Continuation) async {
        _ = try? await venue() // refreshes the access token if it expired
        guard let access = await tokens.access,
              let url = URL(string: host.replacingOccurrences(of: "http", with: "ws") + "/ws/staff/orders") else { return }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization")
        let socket = session.webSocketTask(with: request)
        socket.resume()
        defer { socket.cancel(with: .goingAway, reason: nil) }
        while !Task.isCancelled {
            guard let message = try? await socket.receive() else { return }
            let data: Data?
            switch message {
            case .string(let text): data = text.data(using: .utf8)
            case .data(let d): data = d
            @unknown default: data = nil
            }
            if let data, let event = try? JSON.decoder.decode(SocketEvent.self, from: data) {
                continuation.yield(event.order)
            }
        }
    }

    // MARK: Plumbing

    private func call<T: Decodable>(_ method: String, _ path: String) async throws -> T {
        try await call(method, path, body: Optional<String>.none)
    }

    private func call<T: Decodable, B: Encodable>(_ method: String, _ path: String, body: B?) async throws -> T {
        let data = try await authorized(method, path, body: body.map { try JSON.encoder.encode($0) })
        return try JSON.decoder.decode(T.self, from: data)
    }

    private func callNoContent(_ method: String, _ path: String) async throws {
        _ = try await authorized(method, path, body: nil)
    }

    /// Sends with the access token; on 401 refreshes once and retries.
    private func authorized(_ method: String, _ path: String, body: Data?) async throws -> Data {
        guard let access = await tokens.access else { throw BackendError.unauthorized }
        var (data, status) = try await raw(method, path, body: body, token: access)
        if status == 401 {
            guard let fresh = try await refresh() else { throw BackendError.unauthorized }
            (data, status) = try await raw(method, path, body: body, token: fresh)
        }
        guard (200..<300).contains(status) else {
            if status == 401 { throw BackendError.unauthorized }
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String
            throw BackendError.server(status, message)
        }
        return data
    }

    private func refresh() async throws -> String? {
        guard let refreshToken = await tokens.refresh else { return nil }
        let body = try JSON.encoder.encode(["refreshToken": refreshToken])
        let (data, status) = try await raw("POST", "/api/v1/auth/refresh", body: body, token: nil)
        guard (200..<300).contains(status), let auth = try? JSON.decoder.decode(AuthResponse.self, from: data) else {
            await tokens.clear()
            return nil
        }
        await tokens.save(access: auth.accessToken, refresh: auth.refreshToken)
        return auth.accessToken
    }

    private func raw(_ method: String, _ path: String, body: Data?, token: String?) async throws -> (Data, Int) {
        guard let url = URL(string: host + path) else { throw BackendError.offline }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw BackendError.offline
        }
    }
}

/// Access + refresh tokens, kept in the Keychain so the tablet stays signed in.
actor TokenStore {
    static let accessKey = "vendor_access_token"
    static let refreshKey = "vendor_refresh_token"

    // In memory first: an unsigned simulator build cannot write to the Keychain,
    // so the Keychain only carries the session across app restarts.
    private var accessToken: String? = Keychain.get(TokenStore.accessKey)
    private var refreshToken: String? = Keychain.get(TokenStore.refreshKey)

    var access: String? { accessToken }
    var refresh: String? { refreshToken }

    func save(access: String, refresh: String) {
        accessToken = access
        refreshToken = refresh
        Keychain.set(access, for: Self.accessKey)
        Keychain.set(refresh, for: Self.refreshKey)
    }

    func clear() {
        accessToken = nil
        refreshToken = nil
        Keychain.delete(Self.accessKey)
        Keychain.delete(Self.refreshKey)
    }
}

enum Keychain {
    static func set(_ value: String, for key: String) {
        delete(key)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ key: String) {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key] as CFDictionary)
    }
}
