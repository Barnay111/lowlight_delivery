import SwiftUI

struct OrdersView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var store: CourierStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ShiftCard()

                    if !store.active.isEmpty {
                        sectionTitle("Мои заказы")
                        ForEach(store.active) { ActiveOrderCard(order: $0) }
                    }

                    if store.onShift {
                        sectionTitle(store.available.isEmpty ? "Новых заказов пока нет" : "Новые заказы")
                        if store.available.isEmpty {
                            emptyState("bell", "Когда заведение примет заказ на доставку,\nон появится здесь и прозвучит сигнал.")
                        }
                        ForEach(store.available) { OfferCard(order: $0) }
                    } else if store.active.isEmpty {
                        emptyState("moon.zzz", "Вы не на смене.\nНачните смену, чтобы получать заказы.")
                    }
                }
                .padding(16)
            }
            .background(PColor.background.ignoresSafeArea())
            .navigationTitle("Заказы")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if session.mode == .demo {
                        Text("ДЕМО").font(.system(size: 12, weight: .bold)).foregroundStyle(PColor.primary)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(PColor.primaryLight).clipShape(Capsule())
                    }
                }
            }
            .refreshable { await store.refresh() }
            .alert("Не получилось", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(store.error ?? "") }
            .sheet(item: $store.lastDelivered) { DeliveredSheet(order: $0).presentationDetents([.medium]) }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(PColor.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    private func emptyState(_ icon: String, _ text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 36)).foregroundStyle(PColor.textSecondary.opacity(0.6))
            Text(text).font(.system(size: 15)).foregroundStyle(PColor.textSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - Shift

struct ShiftCard: View {
    @EnvironmentObject private var store: CourierStore
    @State private var busy = false

    var body: some View {
        let on = store.onShift
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(on ? "Вы на смене" : "Вы не на смене")
                        .font(.system(size: 20, weight: .bold)).foregroundStyle(on ? .white : PColor.text)
                    Text("Сегодня: \(plural(store.me?.todayDeliveries ?? 0, "доставка", "доставки", "доставок")) · \(Money.tenge(store.me?.todayEarnings ?? 0))")
                        .font(.system(size: 14)).foregroundStyle(on ? .white.opacity(0.85) : PColor.textSecondary)
                }
                Spacer()
                Circle().fill(on ? Color.white : PColor.textSecondary.opacity(0.4)).frame(width: 12, height: 12)
            }
            Button {
                Task { busy = true; await store.toggleShift(); busy = false }
            } label: {
                if busy { ProgressView().tint(on ? PColor.green : .white) } else { Text(on ? "Закончить смену" : "Начать смену") }
            }
            .buttonStyle(PrimaryButtonStyle(color: on ? .white.opacity(0.22) : PColor.green))
            .disabled(busy || store.me == nil)
        }
        .padding(18)
        .background(on ? PColor.green : PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Offer

struct OfferCard: View {
    @EnvironmentObject private var store: CourierStore
    let order: CourierOrder

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("+\(Money.tenge(order.payout))")
                    .font(.system(size: 26, weight: .heavy)).foregroundStyle(PColor.green)
                Spacer()
                Text(order.shortNumber).font(.system(size: 14, weight: .semibold)).foregroundStyle(PColor.textSecondary)
            }
            RouteView(order: order, compact: true)
            HStack(spacing: 8) {
                Tag(text: "\(order.itemsCount) шт.", color: PColor.textSecondary)
                if order.cashToCollect > 0 {
                    Tag(text: "Наличные \(Money.tenge(order.cashToCollect))", color: PColor.amber)
                } else {
                    Tag(text: "Оплачено онлайн", color: PColor.blue)
                }
                if order.step == .readyAtVenue { Tag(text: "Уже готов", color: PColor.green) }
            }
            Button("Взять заказ") { Task { await store.accept(order) } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.busy.contains(order.id))
        }
        .padding(16)
        .background(PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Active order

struct ActiveOrderCard: View {
    @EnvironmentObject private var store: CourierStore
    let order: CourierOrder
    @State private var confirmDeliver = false
    @State private var confirmRelease = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(order.shortNumber).font(.system(size: 20, weight: .heavy)).foregroundStyle(PColor.text)
                Text(order.step.title)
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(order.step.color)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(order.step.color.opacity(0.12)).clipShape(Capsule())
                Spacer()
                Text("+\(Money.tenge(order.payout))").font(.system(size: 17, weight: .bold)).foregroundStyle(PColor.green)
            }

            RouteView(order: order, compact: false)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(order.items, id: \.self) { item in
                    Text("\(item.quantity) × \(item.name)").font(.system(size: 15)).foregroundStyle(PColor.text)
                }
            }

            if let notes = order.notes, !notes.isEmpty {
                Label(notes, systemImage: "text.bubble")
                    .font(.system(size: 14, weight: .medium)).foregroundStyle(PColor.text)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: "#FFF8E1")).clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if order.cashToCollect > 0 {
                HStack {
                    Image(systemName: "banknote")
                    Text("Взять с клиента наличными")
                    Spacer()
                    Text(Money.tenge(order.cashToCollect)).fontWeight(.bold)
                }
                .font(.system(size: 15)).foregroundStyle(PColor.text)
                .padding(12).background(PColor.amber.opacity(0.14)).clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Label("Заказ оплачен онлайн — деньги брать не нужно", systemImage: "checkmark.seal")
                    .font(.system(size: 14)).foregroundStyle(PColor.blue)
            }

            actions
        }
        .padding(16)
        .background(PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(order.step.color, lineWidth: 2))
        .confirmationDialog("Заказ передан клиенту?", isPresented: $confirmDeliver, titleVisibility: .visible) {
            Button("Да, доставил") { Task { await store.deliver(order) } }
        } message: {
            Text(order.cashToCollect > 0 ? "Убедитесь, что получили \(Money.tenge(order.cashToCollect)) наличными." : "Заказ оплачен онлайн.")
        }
        .confirmationDialog("Отказаться от заказа?", isPresented: $confirmRelease, titleVisibility: .visible) {
            Button("Отказаться", role: .destructive) { Task { await store.release(order) } }
        } message: {
            Text("Заказ вернётся в общий список, его возьмёт другой курьер.")
        }
    }

    @ViewBuilder
    private var actions: some View {
        let busy = store.busy.contains(order.id)
        switch order.step {
        case .cooking:
            VStack(spacing: 8) {
                Button("Забрал заказ") { Task { await store.pickUp(order) } }
                    .buttonStyle(SecondaryButtonStyle(color: PColor.textSecondary))
                Text("Заведение ещё готовит. Кнопка станет зелёной, когда заказ будет готов.")
                    .font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
                Button("Отказаться от заказа") { confirmRelease = true }
                    .font(.system(size: 14)).foregroundStyle(PColor.red)
            }
            .disabled(busy)
        case .readyAtVenue:
            VStack(spacing: 8) {
                Button("Забрал заказ") { Task { await store.pickUp(order) } }
                    .buttonStyle(PrimaryButtonStyle(color: PColor.green))
                Button("Отказаться от заказа") { confirmRelease = true }
                    .font(.system(size: 14)).foregroundStyle(PColor.red)
            }
            .disabled(busy)
        case .toClient:
            Button("Доставил") { confirmDeliver = true }
                .buttonStyle(PrimaryButtonStyle(color: PColor.blue))
                .disabled(busy)
        case .done, .cancelled:
            EmptyView()
        }
    }
}

/// Venue → client, each with call and map buttons.
struct RouteView: View {
    let order: CourierOrder
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stop(icon: "storefront.fill", color: PColor.primary, title: order.venueName,
                 subtitle: order.venue?.address, phone: order.venue?.phone,
                 map: Maps.url(address: order.venue?.address, latitude: order.venue?.latitude, longitude: order.venue?.longitude))
            Rectangle().fill(PColor.divider).frame(width: 2, height: 14).padding(.leading, 13)
            stop(icon: "house.fill", color: PColor.blue, title: order.deliveryAddress ?? "Адрес не указан",
                 subtitle: order.customerName, phone: order.customerPhone,
                 map: Maps.url(address: order.deliveryAddress, latitude: nil, longitude: nil))
        }
    }

    private func stop(icon: String, color: Color, title: String, subtitle: String?, phone: String?, map: URL?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                .frame(width: 28, height: 28).background(color).clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(PColor.text).lineLimit(2)
                if let subtitle { Text(subtitle).font(.system(size: 14)).foregroundStyle(PColor.textSecondary) }
            }
            Spacer(minLength: 8)
            if !compact {
                if let phone, let url = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                    roundLink(url, icon: "phone.fill")
                }
                if let map { roundLink(map, icon: "map.fill") }
            }
        }
    }

    private func roundLink(_ url: URL, icon: String) -> some View {
        Link(destination: url) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(PColor.primary)
                .frame(width: 38, height: 38).background(PColor.primaryLight).clipShape(Circle())
        }
    }
}

/// Opens the address in 2GIS (the app if installed, otherwise the website).
enum Maps {
    static func url(address: String?, latitude: Double?, longitude: Double?) -> URL? {
        if let latitude, let longitude {
            return URL(string: "https://2gis.kz/geo/\(longitude),\(latitude)")
        }
        guard let address, !address.isEmpty,
              let query = address.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        return URL(string: "https://2gis.kz/search/\(query)")
    }
}

struct Tag: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(color)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(color.opacity(0.12)).clipShape(Capsule())
    }
}

struct DeliveredSheet: View {
    @Environment(\.dismiss) private var dismiss
    let order: CourierOrder

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 64)).foregroundStyle(PColor.green)
            Text("Заказ доставлен").font(.system(size: 24, weight: .bold))
            Text("+\(Money.tenge(order.payout))").font(.system(size: 34, weight: .heavy)).foregroundStyle(PColor.green)
            Text("Доставка \(Money.tenge(order.deliveryFee)) − комиссия Lowlight \(Money.tenge(order.commission))")
                .font(.system(size: 14)).foregroundStyle(PColor.textSecondary)
            Button("Отлично") { dismiss() }.buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
        }
        .padding(24)
    }
}
