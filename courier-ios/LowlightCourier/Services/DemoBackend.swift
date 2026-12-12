import Foundation

/// Sample courier day kept in memory, for showing the app without a server.
/// Venues "finish cooking" a taken order 15 s after it is accepted.
final class DemoBackend: CourierBackend, @unchecked Sendable {
    private let state = DemoState()

    func me() async throws -> CourierMe { await state.me() }
    func setShift(_ onShift: Bool) async throws -> CourierMe { await state.setShift(onShift) }
    func sendLocation(latitude: Double, longitude: Double) async throws {}

    func available() async throws -> [CourierOrder] { await state.available() }
    func active() async throws -> [CourierOrder] { await state.active() }
    func accept(_ id: String) async throws -> CourierOrder { try await state.accept(id) }
    func pickUp(_ id: String) async throws -> CourierOrder { try await state.pickUp(id) }
    func deliver(_ id: String) async throws -> CourierOrder { try await state.deliver(id) }
    func release(_ id: String) async throws { await state.release(id) }
    func earnings(_ period: EarningsPeriod) async throws -> Earnings { await state.earnings(period) }
    func logout() async {}
}

private actor DemoState {
    private var onShift = false
    private var open: [CourierOrder] = []
    private var mine: [CourierOrder] = []
    private var done: [CourierOrder] = []
    private var acceptedAt: [String: Date] = [:]
    private var lastSpawn = Date.distantPast

    private let venues: [CourierOrder.Venue] = [
        .init(id: "v1", name: "Doner na Abaya", address: "пр. Абая, 52", phone: "+7 701 000 00 01", latitude: 43.2389, longitude: 76.9286),
        .init(id: "v2", name: "Bahandi Burger", address: "ул. Жибек Жолы, 115", phone: "+7 701 000 00 02", latitude: 43.2610, longitude: 76.9450),
        .init(id: "v3", name: "Salam Bro", address: "пр. Достык, 38", phone: "+7 701 000 00 03", latitude: 43.2490, longitude: 76.9570),
    ]
    private let clients = ["Айгерим", "Данияр", "Камила", "Ерлан", "Мария", "Тимур"]
    private let addresses = ["ул. Толе би, 101, кв. 12", "мкр. Самал-2, 58", "ул. Сатпаева, 30, подъезд 2",
                             "ул. Розыбакиева, 247", "пр. Аль-Фараби, 77/7"]
    private let dishes = ["Донер с курицей", "Чизбургер", "Картофель фри", "Айран", "Кола 0,5", "Лаваш с говядиной"]

    init() {
        // Two earlier deliveries today, so the earnings screen is not empty.
        for minutesAgo in [140.0, 75.0] {
            var order = makeOrder()
            order.status = "delivered"
            order.deliveredAt = Date().addingTimeInterval(-minutesAgo * 60)
            done.append(order)
        }
    }

    private func makeOrder() -> CourierOrder {
        let fee = Double([600, 700, 800, 900].randomElement()!)
        let commission = (fee * 0.1).rounded(.down)
        let items = (0..<Int.random(in: 1...3)).map { _ in CourierOrder.Item(name: dishes.randomElement()!, quantity: Int.random(in: 1...2)) }
        let total = Double(Int.random(in: 3...12) * 500) + fee
        let cash = Bool.random()
        return CourierOrder(id: UUID().uuidString, status: "preparing", venue: venues.randomElement()!,
                            customerName: clients.randomElement()!, customerPhone: "+7 707 123 45 67",
                            deliveryAddress: addresses.randomElement()!, notes: Bool.random() ? "Домофон не работает, позвоните" : nil,
                            items: items, totalAmount: total, paymentMethod: cash ? "cash" : "kaspi_pay",
                            cashToCollect: cash ? total : 0, deliveryFee: fee, commission: commission, payout: fee - commission,
                            createdAt: Date().addingTimeInterval(-Double.random(in: 60...600)))
    }

    private func refresh() {
        // While on shift, keep 1–3 open offers; a new one appears at most every 25 s.
        if onShift, open.count < 3, Date().timeIntervalSince(lastSpawn) > 25 || open.isEmpty {
            open.append(makeOrder())
            lastSpawn = Date()
        }
        for i in mine.indices where mine[i].status == "preparing" {
            if let at = acceptedAt[mine[i].id], Date().timeIntervalSince(at) > 15 { mine[i].status = "ready" }
        }
    }

    func me() -> CourierMe {
        let today = done.filter { Calendar.current.isDateInToday($0.deliveredAt ?? .distantPast) }
        return CourierMe(id: "demo", fullName: "Демо Курьер", phone: "+7 700 000 00 00", email: nil, onShift: onShift,
                         commissionPercent: 10, todayDeliveries: today.count, todayEarnings: today.reduce(0) { $0 + $1.payout })
    }

    func setShift(_ value: Bool) -> CourierMe { onShift = value; return me() }

    func available() -> [CourierOrder] { refresh(); return onShift ? open : [] }
    func active() -> [CourierOrder] { refresh(); return mine }

    func accept(_ id: String) throws -> CourierOrder {
        guard let index = open.firstIndex(where: { $0.id == id }) else { throw BackendError.server(409, "Заказ уже взял другой курьер") }
        var order = open.remove(at: index)
        order.assignedAt = Date()
        acceptedAt[order.id] = Date()
        mine.append(order)
        return order
    }

    func pickUp(_ id: String) throws -> CourierOrder {
        guard let index = mine.firstIndex(where: { $0.id == id }) else { throw BackendError.server(404, "Заказ не найден") }
        guard mine[index].status == "ready" else {
            throw BackendError.server(409, "Заказ ещё готовится — дождитесь, пока заведение отметит его готовым")
        }
        mine[index].status = "delivering"
        mine[index].pickedUpAt = Date()
        return mine[index]
    }

    func deliver(_ id: String) throws -> CourierOrder {
        guard let index = mine.firstIndex(where: { $0.id == id }) else { throw BackendError.server(404, "Заказ не найден") }
        var order = mine.remove(at: index)
        order.status = "delivered"
        order.deliveredAt = Date()
        done.insert(order, at: 0)
        return order
    }

    func release(_ id: String) {
        guard let index = mine.firstIndex(where: { $0.id == id }) else { return }
        var order = mine.remove(at: index)
        order.assignedAt = nil
        open.append(order)
    }

    func earnings(_ period: EarningsPeriod) -> Earnings {
        let days = period == .today ? 0 : period == .week ? 6 : 29
        let from = Calendar.current.date(byAdding: .day, value: -days, to: Calendar.current.startOfDay(for: Date()))!
        let list = done.filter { ($0.deliveredAt ?? .distantPast) >= from }
        let fees = list.reduce(0) { $0 + $1.deliveryFee }
        let commission = list.reduce(0) { $0 + $1.commission }
        return Earnings(period: period.rawValue, deliveries: list.count, deliveryFees: fees, commission: commission,
                        payout: fees - commission, orders: list)
    }
}
