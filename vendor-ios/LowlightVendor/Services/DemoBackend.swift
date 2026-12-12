import Foundation

/// A sample venue kept in memory, for showing the app without a server.
/// A new order "arrives" every 40 seconds while the orders screen is open.
final class DemoBackend: VendorBackend, @unchecked Sendable {
    private let state = DemoState()

    func venue() async throws -> Venue { await state.venue }
    func setOpen(_ open: Bool) async throws -> Venue { await state.setOpen(open) }
    func setOwnCouriers(_ own: Bool) async throws -> Venue { await state.setOwnCouriers(own) }
    func todayStats() async throws -> TodayStats { await state.stats() }

    func orders() async throws -> [Order] { await state.orders }
    func setStatus(orderId: String, status: OrderStatus) async throws -> Order {
        try await state.setStatus(orderId, status)
    }

    func categories() async throws -> [MenuCategory] { await state.categories }
    func createCategory(_ body: CategoryUpsert) async throws -> MenuCategory { await state.upsertCategory(nil, body) }
    func updateCategory(id: String, _ body: CategoryUpsert) async throws -> MenuCategory { await state.upsertCategory(id, body) }
    func deleteCategory(id: String) async throws { await state.deleteCategory(id) }

    func menuItems() async throws -> [MenuItem] { await state.items }
    func createItem(_ body: MenuItemUpsert) async throws -> MenuItem { await state.upsertItem(nil, body) }
    func updateItem(id: String, _ body: MenuItemUpsert) async throws -> MenuItem { await state.upsertItem(id, body) }
    func deleteItem(id: String) async throws { await state.deleteItem(id) }

    func tables() async throws -> [DiningTable] { await state.tables }
    func createTable(_ body: TableUpsert) async throws -> DiningTable { try await state.upsertTable(nil, body) }
    func updateTable(id: String, _ body: TableUpsert) async throws -> DiningTable { try await state.upsertTable(id, body) }
    func deleteTable(id: String) async throws { await state.deleteTable(id) }
    func rotateTableQR(id: String) async throws -> DiningTable { try await state.rotateTable(id) }

    func events() -> AsyncStream<Order> {
        AsyncStream { continuation in
            let task = Task { [state] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(40))
                    if Task.isCancelled { return }
                    continuation.yield(await state.makeRandomOrder())
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func logout() async {}
}

private actor DemoState {
    var venue = Venue(id: "demo", nameRu: "Doner na Abaya", address: "пр. Абая, 52", phone: "+7 701 000 00 00",
                      city: "Алматы", open: true, deliveryTimeMin: 25, deliveryTimeMax: 40, minimumOrder: 2000,
                      ownCouriers: true, deliveryEnabled: true)

    var categories: [MenuCategory] = [
        MenuCategory(id: "c1", nameRu: "Донеры", sortOrder: 1),
        MenuCategory(id: "c2", nameRu: "Бургеры", sortOrder: 2),
        MenuCategory(id: "c3", nameRu: "Напитки", sortOrder: 3),
    ]

    var items: [MenuItem] = [
        DemoState.item("i1", "c1", "Донер с курицей", "Лаваш, курица, свежие овощи, фирменный соус", 1890),
        DemoState.item("i2", "c1", "Донер с говядиной", "Лаваш, говядина, овощи, чесночный соус", 2290),
        DemoState.item("i3", "c1", "Донер-тарелка", "Мясо, картофель фри, салат, два соуса", 2690),
        DemoState.item("i4", "c2", "Чизбургер", "Говяжья котлета, чеддер, маринованный огурец", 1990),
        DemoState.item("i5", "c2", "Бургер с беконом", "Двойная котлета, бекон, соус барбекю", 2890, stop: true),
        DemoState.item("i6", "c3", "Айран", "0,5 л", 490),
        DemoState.item("i7", "c3", "Кола", "0,5 л", 590),
    ]

    var orders: [Order] = []
    private var counter = 0

    var tables: [DiningTable] = (1...8).map { DemoState.table("\($0)", capacity: $0 <= 4 ? 2 : 4) }

    static func table(_ number: String, capacity: Int) -> DiningTable {
        let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        return DiningTable(id: UUID().uuidString, tableNumber: number, capacity: capacity, qrToken: token,
                           qrUrl: "\(LiveBackend.defaultHost)/t/\(token)")
    }

    init() {
        orders = [
            makeOrder(status: .pending, minutesAgo: 1, lines: [("Донер с курицей", 1890, 2), ("Айран", 490, 2)],
                      name: "Айгерим", address: "ул. Толе би, 101, кв. 12", note: "Без лука, пожалуйста"),
            makeOrder(status: .preparing, minutesAgo: 9, lines: [("Донер-тарелка", 2690, 1), ("Кола", 590, 1)],
                      name: "Данияр", address: "мкр. Самал-2, 58"),
            makeOrder(status: .ready, minutesAgo: 18, lines: [("Чизбургер", 1990, 3)], name: "Мария", address: nil),
            makeOrder(status: .ready, minutesAgo: 6, lines: [("Донер-тарелка", 2690, 2), ("Айран", 490, 2)],
                      name: "Гость", address: nil, note: "Принесите приборы на двоих", table: "4"),
            makeOrder(status: .preparing, minutesAgo: 3, lines: [("Бургер с беконом", 2890, 1), ("Кола", 590, 1)],
                      name: "Тимур", address: nil, table: "7"),
            makeOrder(status: .delivered, minutesAgo: 70, lines: [("Донер с говядиной", 2290, 1)],
                      name: "Ерлан", address: "ул. Сатпаева, 30"),
        ]
    }

    static func item(_ id: String, _ category: String, _ name: String, _ desc: String, _ price: Double, stop: Bool = false) -> MenuItem {
        MenuItem(id: id, categoryId: category, nameRu: name, descriptionRu: desc, price: price,
                 available: true, popular: false, stopList: stop)
    }

    func makeOrder(status: OrderStatus, minutesAgo: Double, lines: [(String, Double, Int)],
                   name: String, address: String?, note: String? = nil, table: String? = nil) -> Order {
        counter += 1
        let items = lines.map { Order.Item(menuItemId: nil, name: $0.0, price: $0.1, quantity: $0.2) }
        let itemsTotal = items.reduce(0) { $0 + $1.price * Double($1.quantity) }
        let fee: Double = address == nil ? 0 : 600
        let type = table != nil ? "dine_in" : (address == nil ? "pickup" : "delivery")
        let payment = table != nil || !counter.isMultiple(of: 2) ? "kaspi_pay" : "cash"
        return Order(id: UUID().uuidString, cafeId: "demo", orderType: type,
                     status: status.rawValue, paymentMethod: payment,
                     paymentStatus: "paid", customerName: name, customerPhone: "+7 707 123 45 6\(counter % 10)",
                     deliveryAddress: address, notes: note, itemsTotal: itemsTotal, deliveryFee: fee,
                     totalAmount: itemsTotal + fee, items: items,
                     createdAt: Date().addingTimeInterval(-minutesAgo * 60),
                     tableId: tables.first { $0.tableNumber == table }?.id, tableNumber: table)
    }

    func makeRandomOrder() -> Order {
        let names = ["Алия", "Нурлан", "Светлана", "Арман", "Камила", "Тимур"]
        let streets = ["ул. Жандосова, 7", "пр. Достык, 89", nil, "ул. Розыбакиева, 247", "мкр. Орбита-1, 15"]
        let menu = items.filter(\.isOrderable).shuffled().prefix(Int.random(in: 1...3))
        // Every other new order comes from a table's QR code.
        let table = Bool.random() ? tables.randomElement()?.tableNumber : nil
        let order = makeOrder(status: .pending, minutesAgo: 0,
                              lines: menu.map { ($0.title, $0.price, Int.random(in: 1...2)) },
                              name: table == nil ? names.randomElement()! : "Гость",
                              address: table == nil ? streets.randomElement()! : nil, table: table)
        orders.insert(order, at: 0)
        return order
    }

    func setOpen(_ open: Bool) -> Venue { venue.open = open; return venue }
    func setOwnCouriers(_ own: Bool) -> Venue { venue.ownCouriers = own; venue.deliveryEnabled = own; return venue }

    func setStatus(_ id: String, _ status: OrderStatus) throws -> Order {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { throw BackendError.server(404, "Заказ не найден") }
        orders[index].status = status.rawValue
        return orders[index]
    }

    func stats() -> TodayStats {
        let counted = orders.filter { $0.status_ != .cancelled && Calendar.current.isDateInToday($0.createdAt ?? .now) }
        let revenue = counted.reduce(0) { $0 + $1.totalAmount }
        return TodayStats(orderCount: counted.count, revenue: revenue,
                          averageCheck: counted.isEmpty ? 0 : revenue / Double(counted.count))
    }

    func upsertCategory(_ id: String?, _ body: CategoryUpsert) -> MenuCategory {
        var category = MenuCategory(id: id ?? UUID().uuidString, nameKk: body.nameKk, nameRu: body.nameRu,
                                    nameEn: body.nameEn, iconUrl: body.iconUrl, sortOrder: body.sortOrder)
        if let index = categories.firstIndex(where: { $0.id == id }) {
            category.sortOrder = body.sortOrder ?? categories[index].sortOrder
            categories[index] = category
        } else {
            category.sortOrder = (categories.compactMap(\.sortOrder).max() ?? 0) + 1
            categories.append(category)
        }
        return category
    }

    func deleteCategory(_ id: String) { categories.removeAll { $0.id == id } }

    func upsertItem(_ id: String?, _ body: MenuItemUpsert) -> MenuItem {
        let item = MenuItem(id: id ?? UUID().uuidString, categoryId: body.categoryId, nameKk: body.nameKk,
                            nameRu: body.nameRu, nameEn: body.nameEn, descriptionKk: body.descriptionKk,
                            descriptionRu: body.descriptionRu, descriptionEn: body.descriptionEn,
                            imageUrl: body.imageUrl, imageKey: body.imageKey, price: body.price,
                            originalPrice: body.originalPrice, available: body.available ?? true,
                            popular: body.popular ?? false, stopList: body.stopList ?? false)
        if let index = items.firstIndex(where: { $0.id == id }) { items[index] = item } else { items.append(item) }
        return item
    }

    func deleteItem(_ id: String) { items.removeAll { $0.id == id } }

    func upsertTable(_ id: String?, _ body: TableUpsert) throws -> DiningTable {
        let number = body.tableNumber.trimmingCharacters(in: .whitespaces)
        if tables.contains(where: { $0.id != id && $0.tableNumber.lowercased() == number.lowercased() }) {
            throw BackendError.server(409, "Стол «\(number)» уже есть")
        }
        if let index = tables.firstIndex(where: { $0.id == id }) {
            tables[index].tableNumber = number
            if let capacity = body.capacity { tables[index].capacity = capacity }
            return tables[index]
        }
        let table = DemoState.table(number, capacity: body.capacity ?? 2)
        tables.append(table)
        return table
    }

    func deleteTable(_ id: String) { tables.removeAll { $0.id == id } }

    func rotateTable(_ id: String) throws -> DiningTable {
        guard let index = tables.firstIndex(where: { $0.id == id }) else { throw BackendError.server(404, "Стол не найден") }
        let fresh = DemoState.table(tables[index].tableNumber, capacity: tables[index].capacity)
        tables[index].qrToken = fresh.qrToken
        tables[index].qrUrl = fresh.qrUrl
        return tables[index]
    }
}
