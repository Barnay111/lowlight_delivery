import SwiftUI

struct VenueView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var orders: OrdersStore
    @State private var stats: TodayStats?
    @State private var confirmLogout = false
    @State private var savingCouriers = false
    @AppStorage(Chime.levelKey) private var alertLevel = Chime.Level.medium.rawValue

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(session.venue?.title ?? "Заведение").font(.system(size: 22, weight: .bold))
                        if let address = session.venue?.address {
                            Text(Array(NSOrderedSet(array: [session.venue?.city, address].compactMap { $0 })).compactMap { $0 as? String }.joined(separator: ", "))
                                .foregroundStyle(PColor.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)

                    Toggle(isOn: Binding(
                        get: { session.venue?.open ?? false },
                        set: { value in Task { if let v = try? await session.backend?.setOpen(value) { session.venue = v } } }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Принимаем заказы")
                            Text(session.venue?.open == true ? "Заведение видно клиентам" : "Заведение скрыто от клиентов")
                                .font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
                        }
                    }
                    .tint(PColor.green)
                }

                Section("Сегодня") {
                    HStack(spacing: 0) {
                        stat("Заказов", stats.map { "\($0.orderCount)" } ?? "—")
                        Divider()
                        stat("Выручка", stats.map { Money.tenge($0.revenue) } ?? "—")
                        Divider()
                        stat("Средний чек", stats.map { Money.tenge($0.averageCheck) } ?? "—")
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    Picker("Громкость", selection: $alertLevel) {
                        ForEach(Chime.Level.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: alertLevel) { Chime.shared.play() }
                    Button("Проверить звук") { Chime.shared.play() }
                } header: {
                    Text("Сигнал нового заказа")
                } footer: {
                    Text("Мягкий колокольчик повторяется каждые 15 секунд, пока заказ не принят.")
                }

                if let venue = session.venue {
                    Section {
                        Toggle(isOn: Binding(
                            get: { venue.ownCouriers ?? false },
                            set: { value in Task { await setOwnCouriers(value) } }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Доставляем своими курьерами")
                                Text(venue.ownCouriers == true ? "Клиенты могут заказать доставку" : "Сейчас только самовывоз")
                                    .font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
                            }
                        }
                        .tint(PColor.green)
                        .disabled(savingCouriers)
                        if let min = venue.deliveryTimeMin, let max = venue.deliveryTimeMax {
                            row("Время доставки", "\(min)–\(max) мин")
                        }
                        if let minimum = venue.minimumOrder { row("Минимальный заказ", Money.tenge(minimum)) }
                        if let phone = venue.phone { row("Телефон", phone) }
                    } header: {
                        Text("Доставка")
                    } footer: {
                        Text("Lowlight пока не нанимает курьеров: доставку выполняют курьеры заведения. Для клиента она бесплатна, а в приложении указано, что заказ везёт курьер заведения. Готовый заказ отметьте «Передан нашему курьеру», а после вручения — «Доставлен клиенту».")
                    }
                }

                Section {
                    Button(session.mode == .demo ? "Выйти из демо" : "Выйти из аккаунта", role: .destructive) {
                        confirmLogout = true
                    }
                } footer: {
                    Text(session.mode == .demo
                         ? "Демо-режим: данные хранятся только на этом устройстве. Новый заказ приходит раз в 40 секунд."
                         : "Подключено к серверу Lowlight.")
                }
            }
            .navigationTitle("Заведение")
            .task(id: orders.orders.count) { await loadStats() }
            .refreshable {
                if let v = try? await session.backend?.venue() { session.venue = v }
                await loadStats()
            }
            .confirmationDialog("Выйти?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Выйти", role: .destructive) { Task { await session.signOut() } }
            } message: {
                Text("Пока вы не войдёте снова, новые заказы на этом устройстве не будут приходить.")
            }
        }
    }

    private func setOwnCouriers(_ value: Bool) async {
        savingCouriers = true
        defer { savingCouriers = false }
        if let updated = try? await session.backend?.setOwnCouriers(value) { session.venue = updated }
    }

    private func loadStats() async {
        stats = try? await session.backend?.todayStats()
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.system(size: 12)).foregroundStyle(PColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(PColor.textSecondary) }
    }
}
