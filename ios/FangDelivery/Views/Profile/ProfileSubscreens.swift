import SwiftUI
import UserNotifications

// MARK: - Support contacts (replace with the real ones)
enum SupportContacts {
    static let phone = "+77000000000"
    static let phoneDisplay = "+7 700 000 00 00"
    static let whatsapp = "77000000000"
    static let email = "support@fangdelivery.kz"
}

// MARK: - Order history storage
struct OrderRecord: Identifiable, Codable {
    struct Line: Codable, Hashable {
        let name: String
        let quantity: Int
        let price: Double
    }
    var id: String { order.id }
    let order: PlacedOrder
    let restaurantId: String
    let lines: [Line]

    var isPickup: Bool { order.orderType == OrderType.pickup.rawValue }
    /// Mock status until the backend sends real ones
    var isFinished: Bool { Date().timeIntervalSince(order.createdAt) > 60 * 60 }
    var statusTitle: String {
        if isFinished { return isPickup ? tr("status_picked_up") : tr("status_delivered") }
        return isPickup ? tr("status_preparing") : tr("status_on_the_way")
    }
}

final class OrderHistoryManager: ObservableObject {
    static let shared = OrderHistoryManager()
    private let storageKey = "order_history_v1"
    @Published private(set) var records: [OrderRecord] = []

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([OrderRecord].self, from: data) {
            records = saved
        }
    }

    func add(_ order: PlacedOrder, restaurantId: String, items: [CartItem]) {
        let lines = items.map { OrderRecord.Line(name: $0.options.isEmpty ? $0.menuItem.name : "\($0.menuItem.name) (\($0.optionsSummary))", quantity: $0.quantity, price: $0.unitPrice) }
        records.insert(OrderRecord(order: order, restaurantId: restaurantId, lines: lines), at: 0)
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Saved cards storage
/// Stores only masked card data (brand, last 4 digits, expiry, holder).
/// The full number and CVV must go to the payment provider for tokenization — never to the device storage.
final class SavedCardsManager: ObservableObject {
    static let shared = SavedCardsManager()
    private let cardsKey = "saved_cards_v1"
    private let selectedKey = "selected_card_v1"

    @Published private(set) var cards: [SavedCard] = []
    @Published var selectedId: String? {
        didSet { UserDefaults.standard.set(selectedId, forKey: selectedKey) }
    }

    var selected: SavedCard? { cards.first { $0.id == selectedId } ?? cards.first }

    private init() {
        if let data = UserDefaults.standard.data(forKey: cardsKey),
           let saved = try? JSONDecoder().decode([SavedCard].self, from: data) {
            cards = saved
        }
        selectedId = UserDefaults.standard.string(forKey: selectedKey)
    }

    func add(_ card: SavedCard) {
        cards.append(card)
        selectedId = card.id
        persist()
    }

    func clearAll() {
        cards = []
        selectedId = nil
        persist()
    }

    func remove(_ card: SavedCard) {
        cards.removeAll { $0.id == card.id }
        if selectedId == card.id { selectedId = cards.first?.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(cards) {
            UserDefaults.standard.set(data, forKey: cardsKey)
        }
    }
}

// MARK: - Shared sub-screen chrome
private struct SubscreenChrome: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let title: String
    func body(content: Content) -> some View {
        content
            .background(AppColor.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                    }
                }
            }
    }
}

private extension View {
    func subscreen(_ title: String) -> some View { modifier(SubscreenChrome(title: title)) }

    func card() -> some View {
        self
            .background(AppColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppMetrics.cardRadius))
            .cardShadow()
    }
}

// MARK: - Payment Methods (cards only)
struct PaymentMethodsScreen: View {
    @ObservedObject var cardsManager = SavedCardsManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var showAddCard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("payment_cards_hint"))
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(cardsManager.cards) { card in
                        SavedCardRow(
                            card: card,
                            isSelected: cardsManager.selected?.id == card.id,
                            onSelect: { withAnimation(.easeInOut(duration: 0.15)) { cardsManager.selectedId = card.id } },
                            onDelete: { withAnimation { cardsManager.remove(card) } }
                        )
                        Divider().padding(.leading, 64)
                    }

                    Button { showAddCard = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(AppColor.primary)
                                .frame(width: 36, height: 36)
                                .background(AppColor.primaryLight)
                                .clipShape(Circle())
                            Text(tr("add_card"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(AppColor.primary)
                            Spacer()
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .card()
            }
            .padding(AppMetrics.defaultPadding)
        }
        .subscreen(tr("payment_methods"))
        .sheet(isPresented: $showAddCard) { AddCardView() }
    }
}

struct SavedCardRow: View {
    let card: SavedCard
    let isSelected: Bool
    var onSelect: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onSelect) {
                HStack(spacing: 14) {
                    Image(systemName: "creditcard")
                        .font(.system(size: 17))
                        .foregroundColor(AppColor.primary)
                        .frame(width: 36, height: 36)
                        .background(AppColor.primaryLight)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.maskedTitle)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                        Text("\(tr("card_expires")) \(card.expiry)")
                            .font(.system(size: 12))
                            .foregroundColor(AppColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundColor(isSelected ? AppColor.primary : AppColor.textMuted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 15))
                    .foregroundColor(AppColor.textMuted)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("delete_card"))
        }
        .padding(14)
    }
}

// MARK: - Add card sheet
struct AddCardView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var localizationManager = LocalizationManager.shared
    @State private var number = ""
    @State private var expiry = ""
    @State private var cvv = ""
    @State private var holder = ""

    private var digits: String { number.filter(\.isNumber) }
    private var numberValid: Bool { (13...19).contains(digits.count) && AddCardView.luhn(digits) }
    private var expiryValid: Bool {
        let d = expiry.filter(\.isNumber)
        guard d.count == 4, let mm = Int(d.prefix(2)), let yy = Int(d.suffix(2)), (1...12).contains(mm) else { return false }
        let now = Calendar.current.dateComponents([.year, .month], from: Date())
        let curYY = (now.year ?? 2000) % 100, curMM = now.month ?? 1
        return yy > curYY || (yy == curYY && mm >= curMM)
    }
    private var cvvValid: Bool { (3...4).contains(cvv.count) }
    private var canSave: Bool { numberValid && expiryValid && cvvValid }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("0000 0000 0000 0000", text: $number)
                            .keyboardType(.numberPad)
                            .textContentType(.creditCardNumber)
                            .onChange(of: number) { _, v in
                                let f = AddCardView.formatNumber(v)
                                if f != v { number = f }
                            }
                        if !digits.isEmpty {
                            Text(SavedCard.Brand.detect(digits).title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(AppColor.textSecondary)
                        }
                    }
                } header: {
                    Text(tr("card_number"))
                } footer: {
                    if digits.count >= 13 && !numberValid {
                        Text(tr("card_invalid_number")).foregroundColor(AppColor.primary)
                    }
                }

                Section {
                    HStack(spacing: 12) {
                        TextField(tr("card_expiry_placeholder"), text: $expiry)
                            .keyboardType(.numberPad)
                            .onChange(of: expiry) { _, v in
                                let f = AddCardView.formatExpiry(v)
                                if f != v { expiry = f }
                            }
                        Divider()
                        SecureField("CVV", text: $cvv)
                            .keyboardType(.numberPad)
                            .onChange(of: cvv) { _, v in
                                let f = String(v.filter(\.isNumber).prefix(4))
                                if f != v { cvv = f }
                            }
                    }
                } footer: {
                    if expiry.filter(\.isNumber).count == 4 && !expiryValid {
                        Text(tr("card_invalid_expiry")).foregroundColor(AppColor.primary)
                    }
                }

                Section(tr("card_holder")) {
                    TextField("IVAN IVANOV", text: $holder)
                        .textContentType(.name)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }

                Section {
                    Label(tr("card_security_note"), systemImage: "lock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            .navigationTitle(tr("add_card"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("cancel")) { dismiss() }
                        .tint(AppColor.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("save")) {
                        // TODO: send number/expiry/CVV to the payment provider (tokenization) and store its token.
                        SavedCardsManager.shared.add(SavedCard(
                            brand: SavedCard.Brand.detect(digits),
                            last4: String(digits.suffix(4)),
                            expiry: expiry,
                            holder: holder.trimmingCharacters(in: .whitespaces).uppercased()
                        ))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .tint(AppColor.primary)
                    .disabled(!canSave)
                }
            }
        }
    }

    static func formatNumber(_ input: String) -> String {
        let d = String(input.filter(\.isNumber).prefix(19))
        return stride(from: 0, to: d.count, by: 4).map { i -> String in
            let start = d.index(d.startIndex, offsetBy: i)
            let end = d.index(start, offsetBy: min(4, d.count - i))
            return String(d[start..<end])
        }.joined(separator: " ")
    }

    static func formatExpiry(_ input: String) -> String {
        let d = String(input.filter(\.isNumber).prefix(4))
        return d.count > 2 ? "\(d.prefix(2))/\(d.dropFirst(2))" : d
    }

    static func luhn(_ digits: String) -> Bool {
        var sum = 0
        for (i, ch) in digits.reversed().enumerated() {
            guard var n = ch.wholeNumberValue else { return false }
            if i % 2 == 1 { n *= 2; if n > 9 { n -= 9 } }
            sum += n
        }
        return sum % 10 == 0
    }
}

// MARK: - Order History
struct OrderHistoryScreen: View {
    @ObservedObject var history = OrderHistoryManager.shared
    @ObservedObject var localizationManager = LocalizationManager.shared

    var body: some View {
        Group {
            if history.records.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "bag")
                        .font(.system(size: 44))
                        .foregroundColor(AppColor.textMuted)
                    Text(tr("no_orders_yet"))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(AppColor.textPrimary)
                    Text(tr("no_orders_hint"))
                        .font(.system(size: 13))
                        .foregroundColor(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(history.records) { record in
                            NavigationLink(value: record.id) {
                                orderCard(record)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(AppMetrics.defaultPadding)
                }
            }
        }
        .subscreen(tr("order_history"))
        .navigationDestination(for: String.self) { id in
            if let record = history.records.first(where: { $0.id == id }) {
                OrderDetailScreen(record: record)
            }
        }
    }

    private func orderCard(_ record: OrderRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(record.order.restaurantName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                Spacer()
                Text(formatTenge(record.order.total))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
            }
            Text(record.lines.map { "\($0.quantity)× \($0.name)" }.joined(separator: ", "))
                .font(.system(size: 13))
                .foregroundColor(AppColor.textSecondary)
                .lineLimit(2)
            HStack(spacing: 6) {
                StatusPill(record: record)
                Image(systemName: record.isPickup ? "bag" : "bicycle")
                    .font(.system(size: 11))
                    .foregroundColor(AppColor.textMuted)
                Text(OrderHistoryScreen.dateText(record.order.createdAt))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textMuted)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(AppColor.textMuted)
            }
        }
        .padding(14)
        .card()
    }

    static func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: LocalizationManager.shared.currentLanguage == .en ? "en_US" : (LocalizationManager.shared.currentLanguage == .kk ? "kk_KZ" : "ru_RU"))
        f.dateFormat = "d MMM, HH:mm"
        return f.string(from: date)
    }
}

private struct StatusPill: View {
    let record: OrderRecord
    var body: some View {
        Text(record.statusTitle)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(record.isFinished ? AppColor.textSecondary : AppColor.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(record.isFinished ? AppColor.background : AppColor.primaryLight)
            .clipShape(Capsule())
    }
}

struct OrderDetailScreen: View {
    let record: OrderRecord
    @ObservedObject var localizationManager = LocalizationManager.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(record.order.restaurantName)
                            .font(.system(size: 17, weight: .bold))
                        Spacer()
                        StatusPill(record: record)
                    }
                    infoRow(icon: "number", text: record.order.id)
                    infoRow(icon: "calendar", text: OrderHistoryScreen.dateText(record.order.createdAt))
                    infoRow(icon: record.isPickup ? "bag" : "mappin.and.ellipse",
                            text: (record.isPickup ? tr("order_type_pickup") : tr("order_type_delivery")) + " · " + record.order.address)
                    infoRow(icon: "creditcard", text: record.order.paymentMethod)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                VStack(spacing: 10) {
                    ForEach(record.lines, id: \.self) { line in
                        HStack(alignment: .top) {
                            Text("\(line.quantity)×")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(AppColor.primary)
                                .frame(width: 30, alignment: .leading)
                            Text(line.name)
                                .font(.system(size: 14))
                            Spacer()
                            Text(formatTenge(line.price * Double(line.quantity)))
                                .font(.system(size: 14, weight: .medium))
                        }
                    }
                    Divider()
                    sumRow(tr("subtotal"), record.order.subtotal)
                    if !record.isPickup { sumRow(tr("delivery_fee"), record.order.deliveryFee) }
                    if record.order.discount > 0 { sumRow(tr("discount"), -record.order.discount) }
                    HStack {
                        Text(tr("total")).font(.system(size: 16, weight: .bold))
                        Spacer()
                        Text(formatTenge(record.order.total)).font(.system(size: 16, weight: .bold))
                    }
                }
                .foregroundColor(AppColor.textPrimary)
                .padding(16)
                .card()
            }
            .padding(AppMetrics.defaultPadding)
        }
        .subscreen(tr("order_details"))
    }

    private func infoRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundColor(AppColor.textMuted)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(AppColor.textSecondary)
        }
    }

    private func sumRow(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).font(.system(size: 14)).foregroundColor(AppColor.textSecondary)
            Spacer()
            Text(formatTenge(value)).font(.system(size: 14))
        }
    }
}

// MARK: - Notifications
struct NotificationsSettingsScreen: View {
    @ObservedObject var localizationManager = LocalizationManager.shared
    @AppStorage("notif_order_status") private var orderStatus = true
    @AppStorage("notif_promos") private var promos = false
    @AppStorage("notif_sound") private var sound = true
    @State private var systemDenied = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if systemDenied {
                    HStack(spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .foregroundColor(AppColor.primary)
                        Text(tr("notif_denied"))
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textPrimary)
                        Spacer()
                        Button(tr("open_settings")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .tint(AppColor.primary)
                    }
                    .padding(14)
                    .card()
                }

                VStack(spacing: 0) {
                    toggleRow(icon: "shippingbox.fill", title: tr("notif_order_status"), subtitle: tr("notif_order_status_sub"), isOn: $orderStatus)
                    Divider().padding(.leading, 56)
                    toggleRow(icon: "tag.fill", title: tr("notif_promos"), subtitle: tr("notif_promos_sub"), isOn: $promos)
                    Divider().padding(.leading, 56)
                    toggleRow(icon: "speaker.wave.2.fill", title: tr("notif_sound"), subtitle: nil, isOn: $sound)
                }
                .card()
            }
            .padding(AppMetrics.defaultPadding)
        }
        .subscreen(tr("notifications"))
        .task { await refreshSystemStatus() }
        .onChange(of: orderStatus) { _, on in if on { requestPermission() } }
        .onChange(of: promos) { _, on in if on { requestPermission() } }
    }

    private func toggleRow(icon: String, title: String, subtitle: String?, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundColor(AppColor.primary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(AppColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(AppColor.primary)
        }
        .padding(14)
    }

    private func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            Task { await refreshSystemStatus() }
        }
    }

    private func refreshSystemStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        await MainActor.run { systemDenied = settings.authorizationStatus == .denied }
    }
}

// MARK: - Help & Support
struct HelpSupportScreen: View {
    @ObservedObject var localizationManager = LocalizationManager.shared
    @Environment(\.openURL) private var openURL
    @State private var expanded: Int? = nil

    private let faqKeys = ["faq_delivery_cost", "faq_delivery_time", "faq_pickup", "faq_payment", "faq_cancel", "faq_wrong_order"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 0) {
                    contactRow(icon: "phone.fill", title: tr("support_call"), detail: SupportContacts.phoneDisplay) {
                        open("tel:\(SupportContacts.phone)")
                    }
                    Divider().padding(.leading, 56)
                    contactRow(icon: "message.fill", title: "WhatsApp", detail: tr("support_whatsapp_sub")) {
                        open("https://wa.me/\(SupportContacts.whatsapp)")
                    }
                    Divider().padding(.leading, 56)
                    contactRow(icon: "envelope.fill", title: tr("support_email"), detail: SupportContacts.email) {
                        open("mailto:\(SupportContacts.email)")
                    }
                }
                .card()

                Text(tr("faq_title"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(Array(faqKeys.enumerated()), id: \.offset) { index, key in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { expanded = expanded == index ? nil : index }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(tr("\(key)_q"))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(AppColor.textPrimary)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(AppColor.textMuted)
                                        .rotationEffect(.degrees(expanded == index ? 180 : 0))
                                }
                                if expanded == index {
                                    Text(tr("\(key)_a"))
                                        .font(.system(size: 13))
                                        .foregroundColor(AppColor.textSecondary)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if index < faqKeys.count - 1 { Divider().padding(.leading, 14) }
                    }
                }
                .card()
            }
            .padding(AppMetrics.defaultPadding)
        }
        .subscreen(tr("help_support"))
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { openURL(url) }
    }

    private func contactRow(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundColor(AppColor.primary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(AppColor.textPrimary)
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(AppColor.textMuted)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - My bonuses (one balance per venue)
struct BonusesScreen: View {
    @ObservedObject var loyalty = LoyaltyManager.shared
    @ObservedObject var catalog = CatalogStore.shared
    @ObservedObject var localizationManager = LocalizationManager.shared

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        let venues = loyalty.venues
        ScrollView {
            VStack(spacing: 12) {
                Text(tr("bonus_explainer"))
                    .font(.system(size: 13))
                    .foregroundColor(AppColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .card()

                if venues.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "gift")
                            .font(.system(size: 44))
                            .foregroundColor(AppColor.textMuted)
                        Text(tr("bonus_empty"))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                        Text(tr("bonus_empty_hint"))
                            .font(.system(size: 13))
                            .foregroundColor(AppColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(32)
                } else {
                    ForEach(venues) { venueCard($0) }
                }
            }
            .padding(AppMetrics.defaultPadding)
        }
        .subscreen(tr("my_bonuses"))
        .task { await loyalty.refresh() }
    }

    private func venueCard(_ v: LoyaltyManager.VenueBalance) -> some View {
        let restaurant = catalog.restaurant(id: v.venueKey)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                if let restaurant {
                    FoodVisualView(type: restaurant.imageUrl, size: 44)
                }
                Text(v.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AppColor.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text(formatTenge(v.balance))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.primary)
            }
            if v.pending > 0 {
                Text(String(format: tr("bonus_pending"), formatTenge(v.pending)))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AppColor.discountGreen)
            }
            if let rules = restaurant?.loyalty {
                Text(RestaurantDetailScreen.bonusRulesText(rules))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(tr("bonus_paused"))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textSecondary)
            }
            if let date = v.expiresAt, v.balance > 0 {
                Text(String(format: tr("bonus_expires"), Self.dateFormatter.string(from: date)))
                    .font(.system(size: 12))
                    .foregroundColor(AppColor.textMuted)
            }
        }
        .padding(14)
        .card()
    }
}
