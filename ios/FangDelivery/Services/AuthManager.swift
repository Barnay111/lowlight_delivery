import Foundation
import UIKit
import Combine
import CommonCrypto
import Security
import AuthenticationServices
import CryptoKit

struct AppUser: Codable, Equatable {
    enum Provider: String, Codable { case email, phone, google, apple }
    var id: String
    var name: String
    var email: String?
    var phone: String?
    var provider: Provider
}

/// Login session.
///  - Email + password → backend `/auth/login`, `/auth/register`.
///  - Phone + password → the backend only has phone OTP, so these accounts live on the device for now.
///  - Backend unreachable → email accounts fall back to the same on-device store.
///  - Google → OAuth (PKCE) in ASWebAuthenticationSession, ID token sent to `/auth/google`.
///  - Apple → native Sign in with Apple; the backend has no Apple endpoint yet, so the session is local.
/// Passwords are kept only as PBKDF2 hashes, tokens go to the Keychain.
@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()

    @Published private(set) var user: AppUser?

    private let userKey = "auth_user_v1"
    private let accountsKey = "auth_local_accounts_v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: userKey),
           let saved = try? JSONDecoder().decode(AppUser.self, from: data) {
            user = saved
        }
    }

    // MARK: Email / phone + password

    /// nil on success, otherwise a localization key
    func signIn(identifier: String, password: String, isPhone: Bool) async -> String? {
        if !isPhone {
            switch await AuthAPI.post("login", ["email": identifier, "password": password]) {
            case .ok(let s): finish(s, provider: .email, fallbackName: nil); return nil
            case .rejected(let status): return (400..<500).contains(status) ? "auth_err_wrong" : "auth_err_server"
            case .offline: break
            }
        }
        guard let acc = localAccounts()[identifier],
              let salt = Data(base64Encoded: acc["salt"] ?? ""),
              let hash = Data(base64Encoded: acc["hash"] ?? ""),
              Self.pbkdf2(password, salt: salt) == hash else { return "auth_err_wrong" }
        setUser(AppUser(id: "local-" + Self.shortHash(identifier),
                        name: acc["name"] ?? "",
                        email: isPhone ? nil : identifier,
                        phone: isPhone ? identifier : nil,
                        provider: isPhone ? .phone : .email))
        return nil
    }

    func signUp(identifier: String, password: String, isPhone: Bool) async -> String? {
        // The form has no name field; the backend requires fullName, so use the email's local part
        let name = isPhone ? "" : String(identifier.split(separator: "@").first ?? "")
        if !isPhone {
            switch await AuthAPI.post("register", ["email": identifier, "password": password, "fullName": name,
                                                          "consentVersion": LegalDocs.version]) {
            case .ok(let s): finish(s, provider: .email, fallbackName: name); return nil
            case .rejected(let status):
                return status == 409 ? "auth_err_exists" : (400..<500).contains(status) ? "auth_err_wrong_data" : "auth_err_server"
            case .offline: break
            }
        }
        var accounts = localAccounts()
        if accounts[identifier] != nil { return "auth_err_exists" }
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        accounts[identifier] = [
            "name": "",
            "salt": salt.base64EncodedString(),
            "hash": Self.pbkdf2(password, salt: salt).base64EncodedString()
        ]
        UserDefaults.standard.set(accounts, forKey: accountsKey)
        return await signIn(identifier: identifier, password: password, isPhone: isPhone)
    }

    // MARK: Google

    func signInWithGoogle() async -> String? {
        guard let clientId = (Bundle.main.object(forInfoDictionaryKey: "GoogleIOSClientID") as? String)?
            .trimmingCharacters(in: .whitespaces), !clientId.isEmpty, !clientId.hasPrefix("$(") else {
            return "auth_google_not_configured"
        }
        let result: GoogleOAuth.Result
        do { result = try await GoogleOAuth.signIn(clientId: clientId) }
        catch GoogleOAuth.Failure.cancelled { return nil }
        catch { return "auth_google_failed" }

        switch await AuthAPI.post("google", ["idToken": result.idToken]) {
        case .ok(let s): finish(s, provider: .google, fallbackName: result.name); return nil
        // 4xx = the server refused this Google token; only 5xx means the server itself failed
        case .rejected(let status): return (400..<500).contains(status) ? "auth_google_failed" : "auth_err_server"
        case .offline:
            // Token came straight from Google; without the server keep a local session
            setUser(AppUser(id: "google-" + Self.shortHash(result.email ?? result.idToken),
                            name: result.name ?? result.email ?? "", email: result.email, phone: nil, provider: .google))
            return nil
        }
    }

    // MARK: Apple

    func signInWithApple() async -> String? {
        handleApple(await AppleSignIn.run())
    }

    func handleApple(_ result: Result<ASAuthorization, Error>) -> String? {
        switch result {
        case .failure(let error):
            if let e = error as? ASAuthorizationError, e.code == .canceled { return nil }
            return "auth_apple_failed"
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential else { return "auth_apple_failed" }
            // Apple sends name/email only on the first sign-in: remember them per Apple user id
            let cacheKey = "apple_profile_" + cred.user
            var cached = UserDefaults.standard.dictionary(forKey: cacheKey) as? [String: String] ?? [:]
            let fullName = [cred.fullName?.givenName, cred.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
            if !fullName.isEmpty { cached["name"] = fullName }
            if let email = cred.email { cached["email"] = email }
            UserDefaults.standard.set(cached, forKey: cacheKey)
            // TODO: send cred.identityToken to a backend /auth/apple endpoint once it exists
            setUser(AppUser(id: "apple-" + cred.user, name: cached["name"] ?? "Apple ID",
                            email: cached["email"], phone: nil, provider: .apple))
            return nil
        }
    }

    // MARK: Session

    /// Deletes the account (server first, then this device) and signs out.
    /// nil on success, otherwise a localization key.
    func deleteAccount() async -> String? {
        guard let u = user else { return nil }
        if let token = Keychain.get("access_token") {
            guard let status = await AuthAPI.deleteAccount(token: token), (200..<300).contains(status) else {
                return "delete_account_failed" // server unreachable or refused: don't pretend it's gone
            }
        }
        // Accounts that only exist on this device
        if let id = u.email ?? u.phone {
            var accounts = localAccounts()
            accounts[id] = nil
            UserDefaults.standard.set(accounts, forKey: accountsKey)
        }
        SavedCardsManager.shared.clearAll()
        logout()
        return nil
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: userKey)
        Keychain.delete("access_token")
        Keychain.delete("refresh_token")
        UserProfileManager.shared.update(.empty)
        LoyaltyManager.shared.reset()
        user = nil
    }

    private func finish(_ s: AuthAPI.Session, provider: AppUser.Provider, fallbackName: String?) {
        Keychain.set(s.accessToken, for: "access_token")
        Keychain.set(s.refreshToken, for: "refresh_token")
        Task { await LoyaltyManager.shared.refresh() }
        setUser(AppUser(id: s.user.id, name: s.user.fullName ?? fallbackName ?? s.user.email ?? "",
                        email: s.user.email, phone: nil, provider: provider))
    }

    private func setUser(_ u: AppUser) {
        if let data = try? JSONEncoder().encode(u) { UserDefaults.standard.set(data, forKey: userKey) }
        // Prefill the profile / checkout contact details
        let p = UserProfileManager.shared.profile
        UserProfileManager.shared.update(UserProfile(
            name: u.name.isEmpty ? p.name : u.name,
            phone: u.phone.map(Self.prettyPhone) ?? p.phone,
            email: u.email ?? p.email
        ))
        user = u
    }

    private func localAccounts() -> [String: [String: String]] {
        UserDefaults.standard.dictionary(forKey: accountsKey) as? [String: [String: String]] ?? [:]
    }

    static func prettyPhone(_ p: String) -> String {
        let d = Array(p.filter(\.isNumber))
        guard d.count == 11 else { return p }
        return "+7 \(String(d[1...3])) \(String(d[4...6]))-\(String(d[7...8]))-\(String(d[9...10]))"
    }

    private static func pbkdf2(_ password: String, salt: Data) -> Data {
        var out = Data(count: 32)
        let pw = Array(password.utf8).map { Int8(bitPattern: $0) }
        _ = out.withUnsafeMutableBytes { outPtr in
            salt.withUnsafeBytes { saltPtr in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pw, pw.count,
                                     saltPtr.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 100_000,
                                     outPtr.bindMemory(to: UInt8.self).baseAddress, 32)
            }
        }
        return out
    }

    private static func shortHash(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Sign in with Apple (ASAuthorizationController wrapped in async)

@MainActor
private final class AppleSignIn: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<Result<ASAuthorization, Error>, Never>?
    private static var current: AppleSignIn?

    static func run() async -> Result<ASAuthorization, Error> {
        let helper = AppleSignIn()
        current = helper
        defer { current = nil }
        return await withCheckedContinuation { cont in
            helper.continuation = cont
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = [.fullName, .email]
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = helper
            controller.presentationContextProvider = helper
            controller.performRequests()
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        MainActor.assumeIsolated { continuation?.resume(returning: .success(authorization)); continuation = nil }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        MainActor.assumeIsolated { continuation?.resume(returning: .failure(error)); continuation = nil }
    }

    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }
}

// MARK: - Backend auth API (/api/v1/auth, see backend AuthController)

enum AuthAPI {
    struct Session: Decodable {
        struct User: Decodable { let id: String; let email: String?; let fullName: String? }
        let accessToken: String
        let refreshToken: String
        let user: User
    }

    enum Outcome { case ok(Session), rejected(Int), offline }

    /// DELETE /profile — the backend scrubs the account's personal data. HTTP status, nil when offline.
    static func deleteAccount(token: String) async -> Int? {
        guard let url = URL(string: "\(APIClient.shared.baseURL)/profile") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        guard let (_, resp) = try? await URLSession.shared.data(for: req) else { return nil }
        return (resp as? HTTPURLResponse)?.statusCode
    }

    static func post(_ path: String, _ body: [String: String]) async -> Outcome {
        guard let url = URL(string: "\(APIClient.shared.baseURL)/auth/\(path)") else { return .offline }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status), let s = try? JSONDecoder().decode(Session.self, from: data) else {
                return .rejected(status)
            }
            return .ok(s)
        } catch {
            return .offline
        }
    }
}

// MARK: - Google OAuth 2.0 for iOS (authorization code + PKCE, no SDK)

enum GoogleOAuth {
    struct Result { let idToken: String; let email: String?; let name: String? }
    enum Failure: Error { case cancelled, failed }

    @MainActor
    static func signIn(clientId: String) async throws -> Result {
        // iOS client IDs come with a reversed-client-id redirect scheme
        let scheme = clientId.split(separator: ".").reversed().joined(separator: ".")
        let redirect = "\(scheme):/oauth2redirect"
        let verifier = randomURLSafe(32)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URL
        let state = randomURLSafe(16)

        var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        c.queryItems = [
            .init(name: "client_id", value: clientId),
            .init(name: "redirect_uri", value: redirect),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: "openid email profile"),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
            .init(name: "prompt", value: "select_account")
        ]

        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let session = ASWebAuthenticationSession(url: c.url!, callbackURLScheme: scheme) { url, error in
                if let url { cont.resume(returning: url) }
                else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { cont.resume(throwing: Failure.cancelled) }
                else { cont.resume(throwing: Failure.failed) }
            }
            session.presentationContextProvider = PresentationAnchor.shared
            session.start()
        }

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else { throw Failure.failed }

        var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            .init(name: "code", value: code),
            .init(name: "client_id", value: clientId),
            .init(name: "redirect_uri", value: redirect),
            .init(name: "grant_type", value: "authorization_code"),
            .init(name: "code_verifier", value: verifier)
        ]
        req.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let idToken = json["id_token"] as? String else { throw Failure.failed }

        // Display name/email from the token payload (the backend verifies the signature itself)
        var email: String?, name: String?
        let parts = idToken.split(separator: ".")
        if parts.count > 1, let payload = Data(base64URL: String(parts[1])),
           let claims = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] {
            email = claims["email"] as? String
            name = claims["name"] as? String
        }
        return Result(idToken: idToken, email: email, name: name)
    }

    private static func randomURLSafe(_ n: Int) -> String {
        var b = [UInt8](repeating: 0, count: n)
        _ = SecRandomCopyBytes(kSecRandomDefault, n, &b)
        return Data(b).base64URL
    }

    private final class PresentationAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {
        static let shared = PresentationAnchor()
        func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
            UIApplication.shared.connectedScenes
                .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    init?(base64URL s: String) {
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        self.init(base64Encoded: b)
    }
}

// MARK: - Keychain

enum Keychain {
    static func set(_ value: String, for key: String) {
        delete(key)
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(q as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func delete(_ key: String) {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key] as CFDictionary)
    }
}
