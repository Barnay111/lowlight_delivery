import SwiftUI

/// The waiter's screen: table orders the kitchen has finished, with the table number large
/// enough to read at arm's length, and what is still cooking for which table.
struct HallView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var store: OrdersStore
    // Debug launch argument `-vendorShowTables YES` opens the tables sheet directly (screenshots).
    @State private var showTables = UserDefaults.standard.bool(forKey: "vendorShowTables")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.readyToServe.isEmpty {
                        emptyReady
                    } else {
                        sectionTitle("Отнести к столу", count: store.readyToServe.count, color: PColor.green)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14, alignment: .top)], spacing: 14) {
                            ForEach(store.readyToServe) { ServeCard(order: $0) }
                        }
                    }
                    if !store.cookingForTables.isEmpty {
                        sectionTitle("Готовится", count: store.cookingForTables.count, color: PColor.amber)
                            .padding(.top, 8)
                        VStack(spacing: 8) {
                            ForEach(store.cookingForTables) { CookingRow(order: $0) }
                        }
                    }
                }
                .padding(16)
            }
            .background(PColor.background.ignoresSafeArea())
            .navigationTitle("Зал")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showTables = true } label: { Label("Столы и QR", systemImage: "qrcode") }
                }
            }
            .refreshable { await store.reload() }
            .sheet(isPresented: $showTables) {
                if let backend = session.backend { TablesView(backend: backend) }
            }
        }
    }

    private var emptyReady: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 40))
                .foregroundStyle(PColor.textSecondary.opacity(0.6))
            Text("Нечего нести.\nКогда кухня отметит заказ готовым, здесь появится номер стола и прозвучит сигнал.")
                .font(.system(size: 16)).foregroundStyle(PColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func sectionTitle(_ title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(PColor.text)
            Text("\(count)")
                .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(color).clipShape(Capsule())
        }
    }
}

/// A ready table order: big table number, what to bring, and "served".
private struct ServeCard: View {
    @EnvironmentObject private var store: OrdersStore
    let order: Order

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("СТОЛ").font(.system(size: 13, weight: .heavy)).foregroundStyle(PColor.green)
                    Text(order.tableNumber ?? "?")
                        .font(.system(size: 54, weight: .heavy, design: .rounded))
                        .foregroundStyle(PColor.text)
                        .minimumScaleFactor(0.5).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(order.shortNumber).font(.system(size: 15, weight: .bold)).foregroundStyle(PColor.textSecondary)
                    if let created = order.createdAt {
                        WaitingTime(since: created, urgent: false)
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                ForEach(order.items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(item.quantity) ×").font(.system(size: 17, weight: .bold)).foregroundStyle(PColor.green)
                            .frame(minWidth: 32, alignment: .leading)
                        Text(item.name).font(.system(size: 17, weight: .medium)).foregroundStyle(PColor.text)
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
            Text("\(order.customerName ?? "Гость") · \(order.paymentTitle)")
                .font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
            Button("Подано к столу \(order.tableNumber ?? "")") {
                Task { await store.set(order, to: .delivered) }
            }
            .buttonStyle(PrimaryButtonStyle(color: PColor.green))
            .disabled(store.updating.contains(order.id))
        }
        .padding(16)
        .background(PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(PColor.green, lineWidth: 2))
    }
}

private struct CookingRow: View {
    let order: Order

    var body: some View {
        HStack(spacing: 12) {
            Text(order.tableNumber ?? "?")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .frame(minWidth: 52, minHeight: 52)
                .background(PColor.primaryLight)
                .foregroundStyle(PColor.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(order.items.map { "\($0.quantity)× \($0.name)" }.joined(separator: ", "))
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(PColor.text).lineLimit(2)
                Text(order.shortNumber).font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
            }
            Spacer()
            StatusPill(status: order.status_)
        }
        .padding(12)
        .background(PColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
