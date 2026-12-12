import SwiftUI

struct OrdersView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var store: OrdersStore
    @State private var board: OrderBoard = .new
    @State private var selected: Order?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                boardPicker
                content
            }
            .background(PColor.background.ignoresSafeArea())
            .navigationTitle(session.venue?.title ?? "Заказы")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { OpenBadge() }
                ToolbarItem(placement: .topBarTrailing) {
                    if session.mode == .demo {
                        Text("ДЕМО").font(.system(size: 12, weight: .bold)).foregroundStyle(PColor.primary)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(PColor.primaryLight).clipShape(Capsule())
                    }
                }
            }
            .refreshable { await store.reload() }
            .sheet(item: $selected) { order in
                OrderDetailView(orderId: order.id).presentationDetents([.large])
            }
            .alert("Ошибка", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(store.error ?? "") }
        }
    }

    private var boardPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
            ForEach(OrderBoard.allCases) { item in
                let count = store.orders(in: item).count
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { board = item }
                } label: {
                    HStack(spacing: 6) {
                        Text(item.title).font(.system(size: 15, weight: .semibold)).lineLimit(1).fixedSize()
                        if item != .history && count > 0 {
                            Text("\(count)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(board == item ? PColor.primary : .white)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(board == item ? Color.white : (item == .new ? PColor.primary : PColor.textSecondary))
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundStyle(board == item ? .white : PColor.text)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(board == item ? PColor.primary : PColor.card)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var content: some View {
        let list = store.orders(in: board)
        if store.loading && store.orders.isEmpty {
            Spacer(); ProgressView(); Spacer()
        } else if list.isEmpty {
            ScrollView {
                VStack(spacing: 10) {
                    Image(systemName: board == .new ? "bell" : "tray")
                        .font(.system(size: 40))
                        .foregroundStyle(PColor.textSecondary.opacity(0.6))
                    Text(emptyText).font(.system(size: 16)).foregroundStyle(PColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 120)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(list) { order in
                        OrderCard(order: order) { selected = order }
                    }
                }
                .padding(16)
            }
        }
    }

    private var emptyText: String {
        switch board {
        case .new: return "Новых заказов нет.\nКогда придёт заказ, прозвучит сигнал."
        case .cooking: return "Сейчас ничего не готовится"
        case .ready: return "Нет готовых заказов и заказов в пути"
        case .history: return "Здесь появятся выданные, доставленные и отменённые заказы"
        }
    }
}

/// Open/closed switch in the toolbar: a closed venue is hidden from customers.
struct OpenBadge: View {
    @EnvironmentObject private var session: Session
    @State private var busy = false

    var body: some View {
        let open = session.venue?.open ?? false
        Button {
            Task {
                busy = true
                defer { busy = false }
                if let updated = try? await session.backend?.setOpen(!open) { session.venue = updated }
            }
        } label: {
            HStack(spacing: 6) {
                Circle().fill(open ? PColor.green : PColor.red).frame(width: 8, height: 8)
                Text(open ? "Открыто" : "Закрыто").font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(PColor.text)
            .opacity(busy ? 0.5 : 1)
        }
        .disabled(busy || session.venue == nil)
    }
}

// MARK: - Card

struct OrderCard: View {
    @EnvironmentObject private var store: OrdersStore
    let order: Order
    let onOpen: () -> Void
    @State private var confirmReject = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                ForEach(order.items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(item.quantity) ×").font(.system(size: 16, weight: .bold)).foregroundStyle(PColor.primary)
                            .frame(minWidth: 30, alignment: .leading)
                        Text(item.name).font(.system(size: 16, weight: .medium)).foregroundStyle(PColor.text)
                        Spacer()
                    }
                }
            }
            if let notes = order.notes, !notes.isEmpty {
                Label(notes, systemImage: "text.bubble")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(PColor.noteText)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PColor.noteBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            if order.isDelivery, [.confirmed, .preparing, .ready, .delivering].contains(order.status_) {
                HStack(spacing: 8) {
                    Image(systemName: "bicycle")
                    Text(order.courierName.map { "Курьер: \($0)" } ?? "Везёт ваш курьер")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(PColor.blue)
            }
            HStack {
                Text(order.paymentTitle).font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
                Spacer()
                Text(Money.tenge(order.totalAmount)).font(.system(size: 18, weight: .bold)).foregroundStyle(PColor.text)
            }
            actions
        }
        .padding(16)
        .background(PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(order.status_ == .pending ? PColor.primary : .clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .confirmationDialog("Отклонить заказ \(order.shortNumber)?", isPresented: $confirmReject, titleVisibility: .visible) {
            Button("Отклонить", role: .destructive) { Task { await store.set(order, to: .cancelled) } }
        } message: {
            Text("Клиент получит уведомление, оплата вернётся автоматически.")
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(order.shortNumber).font(.system(size: 20, weight: .heavy)).foregroundStyle(PColor.text)
                    StatusPill(status: order.status_)
                    if let table = order.tableTitle {
                        Label(table, systemImage: "table.furniture")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(PColor.primary)
                            .clipShape(Capsule())
                    }
                }
                Text("\(order.customerName ?? "Клиент") · \(order.typeTitle)")
                    .font(.system(size: 14)).foregroundStyle(PColor.textSecondary)
            }
            Spacer()
            if let created = order.createdAt {
                WaitingTime(since: created, urgent: order.status_ == .pending)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        let busy = store.updating.contains(order.id)
        switch order.status_ {
        case .pending:
            HStack(spacing: 10) {
                Button("Отклонить") { confirmReject = true }
                    .buttonStyle(SecondaryButtonStyle(color: PColor.red))
                Button("Принять") { Task { await store.set(order, to: .preparing) } }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .disabled(busy)
        case .confirmed:
            Button("Начать готовить") { Task { await store.set(order, to: .preparing) } }
                .buttonStyle(PrimaryButtonStyle(color: PColor.amber)).disabled(busy)
        case .preparing:
            Button("Заказ готов") { Task { await store.set(order, to: .ready) } }
                .buttonStyle(PrimaryButtonStyle(color: PColor.green)).disabled(busy)
        case .ready:
            if order.isDineIn {
                Button("Подано к столу \(order.tableNumber ?? "")") { Task { await store.set(order, to: .delivered) } }
                    .buttonStyle(PrimaryButtonStyle(color: PColor.green)).disabled(busy)
            } else if order.isDelivery {
                Button("Передан нашему курьеру") { Task { await store.set(order, to: .delivering) } }
                    .buttonStyle(PrimaryButtonStyle(color: PColor.blue)).disabled(busy)
            } else {
                Button("Выдан клиенту") { Task { await store.set(order, to: .delivered) } }
                    .buttonStyle(PrimaryButtonStyle(color: PColor.blue)).disabled(busy)
            }
        case .delivering:
            // Our own courier carries it: the venue closes the order when it is handed over.
            if order.courierName == nil {
                Button("Доставлен клиенту") { Task { await store.set(order, to: .delivered) } }
                    .buttonStyle(PrimaryButtonStyle(color: PColor.green)).disabled(busy)
            }
        case .delivered, .cancelled:
            EmptyView()
        }
    }
}

struct StatusPill: View {
    let status: OrderStatus
    var body: some View {
        Text(status.title)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(status.color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(status.color.opacity(0.12))
            .clipShape(Capsule())
    }
}

/// "5 мин" since the order came in; turns red after 5 minutes while still unaccepted.
struct WaitingTime: View {
    let since: Date
    let urgent: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let minutes = max(0, Int(context.date.timeIntervalSince(since) / 60))
            let late = urgent && minutes >= 5
            VStack(alignment: .trailing, spacing: 2) {
                Text(minutes < 1 ? "только что" : "\(minutes) мин")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(late ? PColor.red : PColor.text)
                Text(since.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 12)).foregroundStyle(PColor.textSecondary)
            }
        }
    }
}

// MARK: - Detail

struct OrderDetailView: View {
    @EnvironmentObject private var store: OrdersStore
    @Environment(\.dismiss) private var dismiss
    let orderId: String

    var body: some View {
        NavigationStack {
            if let order = store.orders.first(where: { $0.id == orderId }) {
                List {
                    Section {
                        HStack {
                            StatusPill(status: order.status_)
                            Spacer()
                            if let created = order.createdAt {
                                Text(created.formatted(date: .abbreviated, time: .shortened)).foregroundStyle(PColor.textSecondary)
                            }
                        }
                    }
                    Section("Клиент") {
                        row("Имя", order.customerName ?? "—")
                        if let phone = order.customerPhone, !phone.isEmpty {
                            let digits = phone.filter { $0.isNumber || $0 == "+" }
                            if let url = URL(string: "tel:\(digits)") {
                                Link(destination: url) {
                                    HStack { Text("Телефон").foregroundStyle(PColor.text); Spacer(); Text(phone); Image(systemName: "phone.fill") }
                                }
                            }
                        }
                        row("Получение", order.typeTitle)
                        if let table = order.tableNumber { row("Стол", table, bold: true) }
                        if let courier = order.courierName {
                            row("Курьер", [courier, order.courierPhone].compactMap { $0 }.joined(separator: " · "))
                        }
                        if let address = order.deliveryAddress, !address.isEmpty { row("Адрес", address) }
                        if let notes = order.notes, !notes.isEmpty { row("Комментарий", notes) }
                    }
                    Section("Состав · \(order.itemsCount) шт.") {
                        ForEach(order.items, id: \.self) { item in
                            HStack {
                                Text("\(item.quantity) × \(item.name)")
                                Spacer()
                                Text(Money.tenge(item.price * Double(item.quantity))).foregroundStyle(PColor.textSecondary)
                            }
                        }
                    }
                    Section("Оплата") {
                        if let itemsTotal = order.itemsTotal { row("Блюда", Money.tenge(itemsTotal)) }
                        if let fee = order.deliveryFee, fee > 0 { row("Доставка", Money.tenge(fee)) }
                        row("Итого", Money.tenge(order.totalAmount), bold: true)
                        row("Способ", order.paymentTitle)
                    }
                }
                .navigationTitle("Заказ \(order.shortNumber)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            }
        }
    }

    private func row(_ title: String, _ value: String, bold: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(PColor.textSecondary)
            Spacer(minLength: 16)
            Text(value).fontWeight(bold ? .bold : .regular).multilineTextAlignment(.trailing)
        }
    }
}
