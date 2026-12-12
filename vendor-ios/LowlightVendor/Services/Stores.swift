import Foundation
import UIKit

/// Who is signed in, and against which backend.
@MainActor
final class Session: ObservableObject {
    enum Mode: Equatable { case signedOut, live, demo }

    @Published private(set) var mode: Mode = .signedOut
    @Published private(set) var backend: VendorBackend?
    @Published var venue: Venue?

    private let live = LiveBackend()

    init() {
        #if DEBUG
        // Testing aid: launch with `-vendorEmail <email> -vendorPassword <password>` to sign in, or `-vendorDemo YES`.
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "vendorDemo") {
            startDemo()
            return
        }
        if let email = defaults.string(forKey: "vendorEmail"), let password = defaults.string(forKey: "vendorPassword") {
            Task { try? await signIn(email: email, password: password) }
            return
        }
        #endif
        if live.hasSavedSession {
            backend = live
            mode = .live
            Task { await restore() }
        }
    }

    private func restore() async {
        do {
            venue = try await live.venue()
        } catch BackendError.offline {
            // keep the session; screens show the offline state and retry
        } catch {
            await signOut()
        }
    }

    func signIn(email: String, password: String) async throws {
        let venue = try await live.login(email: email, password: password)
        self.venue = venue
        backend = live
        mode = .live
    }

    func startDemo() {
        backend = DemoBackend()
        venue = nil
        mode = .demo
        Task { venue = try? await backend?.venue() }
    }

    func signOut() async {
        await backend?.logout()
        backend = nil
        venue = nil
        mode = .signedOut
    }
}

/// The live orders board: initial load, realtime socket, a 20 s poll as a safety net,
/// and an alert sound while any order is still waiting to be accepted.
@MainActor
final class OrdersStore: ObservableObject {
    @Published private(set) var orders: [Order] = []
    @Published private(set) var loading = false
    @Published var error: String?
    @Published private(set) var updating: Set<String> = []

    private let backend: VendorBackend
    private var tasks: [Task<Void, Never>] = []
    private var knownIds: Set<String> = []
    private var firstLoadDone = false

    init(backend: VendorBackend) {
        self.backend = backend
    }

    var pendingCount: Int { orders.filter { $0.status_ == .pending }.count }

    /// Hall (waiter) view: table orders ready to carry out, longest-waiting first.
    var readyToServe: [Order] {
        orders.filter { $0.isDineIn && $0.status_ == .ready }
            .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }

    /// Table orders still in the kitchen, so the waiter knows what is coming.
    var cookingForTables: [Order] {
        orders.filter { $0.isDineIn && [.pending, .confirmed, .preparing].contains($0.status_) }
            .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }

    func orders(in board: OrderBoard) -> [Order] {
        let list = orders.filter { board.contains($0.status_) }
        // Active boards: oldest first, so the longest-waiting order is on top. History: newest first.
        return board == .history
            ? list.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            : list.sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }

    func start() {
        guard tasks.isEmpty else { return }
        tasks.append(Task { await reload() })
        tasks.append(Task { [weak self, backend] in
            for await order in backend.events() { self?.apply(order) }
        })
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                await self?.reload(silent: true)
            }
        })
        tasks.append(Task { [weak self] in
            // Repeat the alert every 15 s until every new order is accepted or rejected.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                if let self, self.pendingCount > 0 { Self.ring() }
            }
        })
    }

    func stop() {
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
    }

    func reload(silent: Bool = false) async {
        if !silent { loading = true }
        defer { loading = false }
        do {
            let fresh = try await backend.orders()
            let newOnes = fresh.filter { !knownIds.contains($0.id) && $0.status_ == .pending }
            let becameReady = fresh.filter { order in
                order.isDineIn && order.status_ == .ready
                    && orders.first(where: { $0.id == order.id }).map { $0.status_ != .ready } ?? true
            }
            orders = fresh
            knownIds = Set(fresh.map(\.id))
            if firstLoadDone && !newOnes.isEmpty { Self.ring() }
            if firstLoadDone && !becameReady.isEmpty { Self.callWaiter() }
            firstLoadDone = true
            error = nil
        } catch {
            if !silent { self.error = error.localizedDescription }
        }
    }

    func apply(_ order: Order) {
        let isNew = !knownIds.contains(order.id)
        knownIds.insert(order.id)
        let wasReady = orders.first(where: { $0.id == order.id })?.status_ == .ready
        if let index = orders.firstIndex(where: { $0.id == order.id }) {
            orders[index] = order
        } else {
            orders.insert(order, at: 0)
        }
        if isNew && order.status_ == .pending { Self.ring() }
        // The kitchen marked a table order ready: the waiter must carry it out now.
        if order.isDineIn && order.status_ == .ready && !wasReady { Self.callWaiter() }
    }

    func set(_ order: Order, to status: OrderStatus) async {
        updating.insert(order.id)
        defer { updating.remove(order.id) }
        do {
            apply(try await backend.setStatus(orderId: order.id, status: status))
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            self.error = error.localizedDescription
        }
    }

    static func ring() {
        Chime.shared.play()
    }

    /// Double chime + vibration, distinct from the single "new order" chime.
    static func callWaiter() {
        Chime.shared.play()
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            Chime.shared.play()
        }
    }
}

/// Tables of the hall and their QR codes.
@MainActor
final class TablesStore: ObservableObject {
    @Published private(set) var tables: [DiningTable] = []
    @Published private(set) var loading = false
    @Published var error: String?

    let backend: VendorBackend

    init(backend: VendorBackend) {
        self.backend = backend
    }

    func load() async {
        loading = true
        defer { loading = false }
        do {
            tables = Self.sorted(try await backend.tables())
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    @discardableResult
    func save(id: String?, number: String, capacity: Int) async -> Bool {
        let body = TableUpsert(tableNumber: number.trimmingCharacters(in: .whitespaces), capacity: capacity)
        do {
            let saved = id == nil ? try await backend.createTable(body) : try await backend.updateTable(id: id!, body)
            replace(saved)
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func rotate(_ table: DiningTable) async -> DiningTable? {
        do {
            let saved = try await backend.rotateTableQR(id: table.id)
            replace(saved)
            return saved
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func delete(_ table: DiningTable) async {
        do {
            try await backend.deleteTable(id: table.id)
            tables.removeAll { $0.id == table.id }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func replace(_ table: DiningTable) {
        if let index = tables.firstIndex(where: { $0.id == table.id }) { tables[index] = table } else { tables.append(table) }
        tables = Self.sorted(tables)
    }

    /// "2" before "10", "A2" before "A10".
    private static func sorted(_ list: [DiningTable]) -> [DiningTable] {
        list.sorted { $0.tableNumber.localizedStandardCompare($1.tableNumber) == .orderedAscending }
    }
}

/// Menu editor state: categories and dishes of the signed-in venue.
@MainActor
final class MenuStore: ObservableObject {
    @Published private(set) var categories: [MenuCategory] = []
    @Published private(set) var items: [MenuItem] = []
    @Published private(set) var loading = false
    @Published var error: String?

    let backend: VendorBackend

    init(backend: VendorBackend) {
        self.backend = backend
    }

    func items(in category: MenuCategory?) -> [MenuItem] {
        items.filter { $0.categoryId == category?.id }.sorted { $0.title < $1.title }
    }

    /// Dishes whose category was deleted or never set.
    var uncategorized: [MenuItem] {
        let ids = Set(categories.map(\.id))
        return items.filter { $0.categoryId == nil || !ids.contains($0.categoryId!) }
    }

    func load() async {
        loading = true
        defer { loading = false }
        do {
            async let c = backend.categories()
            async let i = backend.menuItems()
            categories = try await c.sorted { ($0.sortOrder ?? 0) < ($1.sortOrder ?? 0) }
            items = try await i
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func toggleStopList(_ item: MenuItem) async {
        var body = MenuItemUpsert(item)
        body.stopList = !item.stopList
        await save(id: item.id, body)
    }

    @discardableResult
    func save(id: String?, _ body: MenuItemUpsert) async -> Bool {
        do {
            let saved: MenuItem
            if let id { saved = try await backend.updateItem(id: id, body) } else { saved = try await backend.createItem(body) }
            if let index = items.firstIndex(where: { $0.id == saved.id }) { items[index] = saved } else { items.append(saved) }
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func delete(_ item: MenuItem) async {
        do {
            try await backend.deleteItem(id: item.id)
            items.removeAll { $0.id == item.id }
        } catch {
            self.error = error.localizedDescription
        }
    }

    @discardableResult
    func saveCategory(id: String?, name: String) async -> Bool {
        let existing = categories.first { $0.id == id }
        let body = CategoryUpsert(nameKk: existing?.nameKk, nameRu: name, nameEn: existing?.nameEn,
                                  iconUrl: existing?.iconUrl,
                                  sortOrder: existing?.sortOrder ?? ((categories.compactMap(\.sortOrder).max() ?? 0) + 1))
        do {
            let saved: MenuCategory
            if let id { saved = try await backend.updateCategory(id: id, body) } else { saved = try await backend.createCategory(body) }
            if let index = categories.firstIndex(where: { $0.id == saved.id }) { categories[index] = saved } else { categories.append(saved) }
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func deleteCategory(_ category: MenuCategory) async {
        do {
            try await backend.deleteCategory(id: category.id)
            categories.removeAll { $0.id == category.id }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
