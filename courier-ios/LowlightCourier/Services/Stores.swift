import Foundation
import CoreLocation
import UIKit

/// Who is signed in, and against which backend.
@MainActor
final class Session: ObservableObject {
    enum Mode: Equatable { case signedOut, live, demo }

    @Published private(set) var mode: Mode = .signedOut
    @Published private(set) var backend: CourierBackend?

    private let live = LiveBackend()

    init() {
        #if DEBUG
        // Testing aid: launch with `-courierEmail <email> -courierPassword <password>`, or `-courierDemo YES`.
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "courierDemo") {
            startDemo()
            return
        }
        if let email = defaults.string(forKey: "courierEmail"), let password = defaults.string(forKey: "courierPassword") {
            Task { try? await signIn(email: email, password: password) }
            return
        }
        #endif
        if live.hasSavedSession {
            backend = live
            mode = .live
        }
    }

    func signIn(email: String, password: String) async throws {
        _ = try await live.login(email: email, password: password)
        backend = live
        mode = .live
    }

    func startDemo() {
        backend = DemoBackend()
        mode = .demo
    }

    func signOut() async {
        _ = try? await backend?.setShift(false)
        await backend?.logout()
        backend = nil
        mode = .signedOut
    }
}

/// Shift, open offers and the courier's own orders. Polls every 8 s while on shift or carrying
/// an order, and chimes when a new offer appears.
@MainActor
final class CourierStore: ObservableObject {
    @Published private(set) var me: CourierMe?
    @Published private(set) var available: [CourierOrder] = []
    @Published private(set) var active: [CourierOrder] = []
    @Published private(set) var busy: Set<String> = []
    @Published var error: String?
    @Published var lastDelivered: CourierOrder?

    let backend: CourierBackend
    private var pollTask: Task<Void, Never>?
    private var seenOffers: Set<String> = []
    private let location = LocationReporter()

    init(backend: CourierBackend) {
        self.backend = backend
        location.onUpdate = { [weak self] lat, lng in
            guard let self, self.me?.onShift == true else { return }
            Task { try? await self.backend.sendLocation(latitude: lat, longitude: lng) }
        }
    }

    var onShift: Bool { me?.onShift ?? false }

    func start() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            await self?.refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(8))
                guard let self else { return }
                if self.onShift || !self.active.isEmpty { await self.refresh(silent: true) }
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
        location.stop()
    }

    func refresh(silent: Bool = false) async {
        do {
            async let meCall = backend.me()
            async let activeCall = backend.active()
            async let availableCall = backend.available()
            let (newMe, newActive, newAvailable) = try await (meCall, activeCall, availableCall)
            me = newMe
            active = newActive
            let fresh = newAvailable.filter { !seenOffers.contains($0.id) }
            if !seenOffers.isEmpty || !available.isEmpty, !fresh.isEmpty, newMe.onShift { Chime.shared.play() }
            seenOffers.formUnion(newAvailable.map(\.id))
            available = newAvailable
            newMe.onShift ? location.start() : location.stop()
            error = nil
        } catch {
            if !silent { self.error = error.localizedDescription }
        }
    }

    func toggleShift() async {
        do {
            me = try await backend.setShift(!onShift)
            seenOffers.removeAll()
            await refresh()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func accept(_ order: CourierOrder) async {
        await act(order) { try await self.backend.accept(order.id) }
    }

    func pickUp(_ order: CourierOrder) async {
        await act(order) { try await self.backend.pickUp(order.id) }
    }

    func deliver(_ order: CourierOrder) async {
        await act(order) {
            let done = try await self.backend.deliver(order.id)
            self.lastDelivered = done
            return done
        }
    }

    func release(_ order: CourierOrder) async {
        await act(order) { try await self.backend.release(order.id); return nil }
    }

    private func act(_ order: CourierOrder, _ action: @escaping () async throws -> CourierOrder?) async {
        busy.insert(order.id)
        defer { busy.remove(order.id) }
        do {
            _ = try await action()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            self.error = error.localizedDescription
        }
        await refresh(silent: true)
    }
}

/// Sends the courier's position to the server while on shift (at most every 30 s).
final class LocationReporter: NSObject, CLLocationManagerDelegate {
    var onUpdate: ((Double, Double) -> Void)?
    private let manager = CLLocationManager()
    private var lastSent = Date.distantPast
    private var running = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 30
    }

    func start() {
        #if DEBUG
        // Screenshot runs: `-courierNoLocation YES` skips the permission prompt.
        if UserDefaults.standard.bool(forKey: "courierNoLocation") { return }
        #endif
        guard !running else { return }
        running = true
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
    }

    func stop() {
        guard running else { return }
        running = false
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last, Date().timeIntervalSince(lastSent) > 30 else { return }
        lastSent = Date()
        onUpdate?(last.coordinate.latitude, last.coordinate.longitude)
    }
}
