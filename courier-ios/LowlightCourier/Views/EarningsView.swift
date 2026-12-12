import SwiftUI

struct EarningsView: View {
    @EnvironmentObject private var store: CourierStore
    @State private var period: EarningsPeriod = .today
    @State private var earnings: Earnings?
    @State private var loading = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Период", selection: $period) {
                        ForEach(EarningsPeriod.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("К выплате").font(.system(size: 14)).foregroundStyle(PColor.textSecondary)
                        Text(Money.tenge(earnings?.payout ?? 0)).font(.system(size: 34, weight: .heavy)).foregroundStyle(PColor.text)
                    }
                    .padding(.vertical, 4)
                    row("Доставок", "\(earnings?.deliveries ?? 0)")
                    row("Оплата за доставки", Money.tenge(earnings?.deliveryFees ?? 0))
                    row("Комиссия Lowlight \(store.me?.commissionPercent ?? 10)%", "− " + Money.tenge(earnings?.commission ?? 0))
                }

                Section("Доставки") {
                    if let orders = earnings?.orders, !orders.isEmpty {
                        ForEach(orders) { order in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(order.venueName).font(.system(size: 16, weight: .medium))
                                    Text([order.deliveredAt?.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ru_RU"))), order.deliveryAddress]
                                        .compactMap { $0 }.joined(separator: " · "))
                                        .font(.system(size: 13)).foregroundStyle(PColor.textSecondary).lineLimit(1)
                                }
                                Spacer()
                                Text("+\(Money.tenge(order.payout))").font(.system(size: 16, weight: .semibold)).foregroundStyle(PColor.green)
                            }
                        }
                    } else {
                        Text(loading ? "Загрузка…" : "За этот период доставок нет").foregroundStyle(PColor.textSecondary)
                    }
                }
            }
            .navigationTitle("Заработок")
            .task(id: "\(period.rawValue)-\(store.me?.todayDeliveries ?? 0)") { await load() }
            .refreshable { await load() }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        earnings = try? await store.backend.earnings(period)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(PColor.textSecondary) }
    }
}

struct ProfileView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var store: CourierStore
    @AppStorage(Chime.levelKey) private var alertLevel = Chime.Level.medium.rawValue
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "person.crop.circle.fill").font(.system(size: 48)).foregroundStyle(PColor.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.me?.fullName ?? "Курьер").font(.system(size: 20, weight: .bold))
                            Text(store.me?.phone ?? store.me?.email ?? "").foregroundStyle(PColor.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)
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
                }

                Section {
                    Text("Вы получаете оплату за доставку минус комиссию Lowlight \(store.me?.commissionPercent ?? 10)%. Например, за доставку 600 ₸ вы получите 540 ₸.")
                        .font(.system(size: 14)).foregroundStyle(PColor.textSecondary)
                } header: {
                    Text("Как считается заработок")
                }

                Section {
                    Button(session.mode == .demo ? "Выйти из демо" : "Выйти из аккаунта", role: .destructive) { confirmLogout = true }
                } footer: {
                    Text(session.mode == .demo ? "Демо-режим: заказы ненастоящие, новый появляется раз в 25 секунд." : "Подключено к серверу Lowlight.")
                }
            }
            .navigationTitle("Профиль")
            .confirmationDialog("Выйти?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Выйти", role: .destructive) { Task { await session.signOut() } }
            } message: {
                Text("Смена закончится, новые заказы перестанут приходить.")
            }
        }
    }
}
