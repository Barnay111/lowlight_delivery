import Foundation
import Security

/// Everything the courier app needs from a server: `LiveBackend` (the Lowlight API,
/// `/api/v1/courier/...`) or `DemoBackend` (sample orders in memory, no server).
protocol CourierBackend: AnyObject, Sendable {
    func me() async throws -> CourierMe
    func setShift(_ onShift: Bool) async throws -> CourierMe
    func sendLocation(latitude: Double, longitude: Double) async throws

    func available() async throws -> [CourierOrder]
    func active() async throws -> [CourierOrder]
    func accept(_ id: String) async throws -> CourierOrder
    func pickUp(_ id: String) async throws -> CourierOrder
    func deliver(_ id: String) async throws -> CourierOrder
    func release(_ id: String) async throws

    func earnings(_ period: EarningsPeriod) async throws -> Earnings
    func logout() async
}

enum BackendError: LocalizedError {
    case unauthorized
    case notACourier
    case server(Int, String?)
    case offline

    var errorDescription: String? {
        switch self {
        case .unauthorized: return "Сессия истекла. Войдите снова."
        case .notACourier: return "Этот аккаунт не зарегистрирован как курьер."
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

final class LiveBackend: CourierBackend, @unchecked Sendable {
    /// iOS simulator reaches the Mac's Docker backend on localhost.
    static let defaultHost = "http://localhost:8081"

    let host: String
    private let tokens = TokenStore()
    private let session: URLSession

    init(host: String = LiveBackend.defaultHost) {
        self.host = host
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        session = URLSession(configuration: config)
    }

    var hasSavedSession: Bool { Keychain.get(TokenStore.refreshKey) != nil }

    private struct AuthResponse: Decodable {
        let accessToken: String
        let refreshToken: String
    }

    /// Signs in and checks the account is a courier (the courier API answers 403 otherwise).
    func login(email: String, password: String) async throws -> CourierMe {
        let body = try JSON.encoder.encode(["email": email, "password": password])
        let (data, status) = try await raw("POST", "/api/v1/auth/login", body: body, token: nil)
        guard (200..<300).contains(status) else {
            if (400..<500).contains(status) { throw BackendError.server(status, "Неверная почта или пароль") }
            throw BackendError.server(status, nil)
        }
        let auth = try JSON.decoder.decode(AuthResponse.self, from: data)
        await tokens.save(access: auth.accessToken, refresh: auth.refreshToken)
        do {
            return try await me()
        } catch BackendError.server(403, _) {
            await tokens.clear()
            throw BackendError.notACourier
        }
    }

    func logout() async {
        if let access = await tokens.access {
            _ = try? await raw("POST", "/api/v1/auth/logout", body: nil, token: access)
        }
        await tokens.clear()
    }

    func me() async throws -> CourierMe { try await call("GET", "/api/v1/courier/me") }
    func setShift(_ onShift: Bool) async throws -> CourierMe { try await call("PATCH", "/api/v1/courier/me/shift", body: ["onShift": onShift]) }
    func sendLocation(latitude: Double, longitude: Double) async throws {
        _ = try await authorized("PUT", "/api/v1/courier/me/location",
                                 body: try JSON.encoder.encode(["latitude": latitude, "longitude": longitude]))
    }

    func available() async throws -> [CourierOrder] { try await call("GET", "/api/v1/courier/orders/available") }
    func active() async throws -> [CourierOrder] { try await call("GET", "/api/v1/courier/orders/active") }
    func accept(_ id: String) async throws -> CourierOrder { try await call("POST", "/api/v1/courier/orders/\(id)/accept") }
    func pickUp(_ id: String) async throws -> CourierOrder { try await call("POST", "/api/v1/courier/orders/\(id)/pickup") }
    func deliver(_ id: String) async throws -> CourierOrder { try await call("POST", "/api/v1/courier/orders/\(id)/deliver") }
    func release(_ id: String) async throws { _ = try await authorized("POST", "/api/v1/courier/orders/\(id)/release", body: nil) }

    func earnings(_ period: EarningsPeriod) async throws -> Earnings {
        try await call("GET", "/api/v1/courier/earnings?period=\(period.rawValue)")
    }

    // MARK: Plumbing

    private func call<T: Decodable>(_ method: String, _ path: String) async throws -> T {
        try JSON.decoder.decode(T.self, from: try await authorized(method, path, body: nil))
    }

    private func call<T: Decodable, B: Encodable>(_ method: String, _ path: String, body: B) async throws -> T {
        try JSON.decoder.decode(T.self, from: try await authorized(method, path, body: try JSON.encoder.encode(body)))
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

/// Tokens in memory, mirrored to the Keychain so the courier stays signed in.
/// (An unsigned simulator build cannot write to the Keychain; memory keeps it working there.)
actor TokenStore {
    static let accessKey = "courier_access_token"
    static let refreshKey = "courier_refresh_token"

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
