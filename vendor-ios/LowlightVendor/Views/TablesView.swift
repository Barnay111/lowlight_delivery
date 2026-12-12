import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// Tables of the hall and their QR codes: add, rename, remove, show and print.
struct TablesView: View {
    @EnvironmentObject private var session: Session
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store: TablesStore
    @State private var editing: TableDraft?
    @State private var shown: DiningTable?
    @State private var pdfURL: URL?

    init(backend: VendorBackend) {
        _store = StateObject(wrappedValue: TablesStore(backend: backend))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.tables) { table in
                        Button { shown = table } label: {
                            HStack(spacing: 14) {
                                Image(uiImage: QRCode.image(for: table.qrUrl, size: 44))
                                    .interpolation(.none).resizable().frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(table.title).font(.system(size: 17, weight: .semibold)).foregroundStyle(PColor.text)
                                    Text(Self.seats(table.capacity)).font(.system(size: 13)).foregroundStyle(PColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(PColor.textSecondary)
                            }
                        }
                        .swipeActions {
                            Button("Удалить", role: .destructive) { Task { await store.delete(table) } }
                            Button("Изменить") { editing = TableDraft(table) }.tint(PColor.blue)
                        }
                    }
                } footer: {
                    Text("Распечатайте QR-код и поставьте на стол. Гость сканирует его камерой, заказывает и оплачивает, а когда кухня отметит заказ готовым, во вкладке «Зал» появится номер стола.")
                }
            }
            .overlay {
                if store.loading && store.tables.isEmpty {
                    ProgressView()
                } else if store.tables.isEmpty {
                    ContentUnavailableView("Столов пока нет", systemImage: "qrcode",
                                           description: Text("Добавьте столы, и у каждого появится свой QR-код с меню."))
                }
            }
            .navigationTitle("Столы и QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Готово") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    if let pdfURL, !store.tables.isEmpty {
                        ShareLink(item: pdfURL) { Label("Печать всех QR", systemImage: "printer") }
                    }
                    Button { editing = TableDraft(next: store.tables) } label: { Label("Добавить стол", systemImage: "plus") }
                }
            }
            .task { await store.load() }
            .task(id: store.tables) { pdfURL = QRSheet.pdf(tables: store.tables, venue: session.venue?.title ?? "") }
            .refreshable { await store.load() }
            .sheet(item: $editing) { draft in
                TableEditView(draft: draft) { number, capacity in
                    await store.save(id: draft.id, number: number, capacity: capacity)
                }
                .presentationDetents([.medium])
            }
            .sheet(item: $shown) { table in
                TableQRView(table: table, venue: session.venue?.title ?? "") {
                    await store.rotate(table)
                }
            }
            .alert("Ошибка", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(store.error ?? "") }
        }
    }
}

extension TablesView {
    /// "1 место", "2 места", "5 мест".
    static func seats(_ n: Int) -> String {
        let mod10 = n % 10, mod100 = n % 100
        if mod10 == 1 && mod100 != 11 { return "\(n) место" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "\(n) места" }
        return "\(n) мест"
    }
}

// MARK: - Edit

struct TableDraft: Identifiable {
    var id: String?
    var number: String
    var capacity: Int

    init(_ table: DiningTable) {
        id = table.id; number = table.tableNumber; capacity = table.capacity
    }

    /// A new table numbered after the highest numeric one.
    init(next tables: [DiningTable]) {
        id = nil
        number = String((tables.compactMap { Int($0.tableNumber) }.max() ?? 0) + 1)
        capacity = 2
    }
}

private struct TableEditView: View {
    @Environment(\.dismiss) private var dismiss
    let draft: TableDraft
    let onSave: (String, Int) async -> Bool
    @State private var number = ""
    @State private var capacity = 2
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Номер или название, например 5 или A2", text: $number)
                    .textInputAutocapitalization(.characters)
                Stepper("Мест за столом: \(capacity)", value: $capacity, in: 1...30)
            }
            .navigationTitle(draft.id == nil ? "Новый стол" : "Стол \(draft.number)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        Task {
                            saving = true
                            defer { saving = false }
                            if await onSave(number, capacity) { dismiss() }
                        }
                    }
                    .disabled(number.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                }
            }
            .onAppear { number = draft.number; capacity = draft.capacity }
        }
    }
}

// MARK: - One table's QR

private struct TableQRView: View {
    @Environment(\.dismiss) private var dismiss
    @State var table: DiningTable
    let venue: String
    let onRotate: () async -> DiningTable?
    @State private var confirmRotate = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    QRCard(table: table, venue: venue)
                        .frame(maxWidth: 360)
                        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
                    ShareLink(item: QRSheet.png(table: table, venue: venue),
                              preview: SharePreview(table.title, image: Image(uiImage: QRCode.image(for: table.qrUrl, size: 200)))) {
                        Label("Отправить или распечатать", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Заменить QR-код") { confirmRotate = true }
                        .buttonStyle(SecondaryButtonStyle(color: PColor.red))
                    Text(table.qrUrl).font(.system(size: 12)).foregroundStyle(PColor.textSecondary)
                        .textSelection(.enabled).multilineTextAlignment(.center)
                }
                .padding(20)
            }
            .background(PColor.background.ignoresSafeArea())
            .navigationTitle(table.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
            .confirmationDialog("Заменить QR-код стола \(table.tableNumber)?", isPresented: $confirmRotate, titleVisibility: .visible) {
                Button("Заменить", role: .destructive) {
                    Task { if let fresh = await onRotate() { table = fresh } }
                }
            } message: {
                Text("Старый QR-код перестанет работать. Распечатайте новый и замените его на столе.")
            }
        }
    }
}

/// What gets printed and put on the table.
struct QRCard: View {
    let table: DiningTable
    let venue: String

    var body: some View {
        VStack(spacing: 12) {
            if !venue.isEmpty {
                Text(venue).font(.system(size: 18, weight: .bold)).foregroundStyle(PColor.text).lineLimit(1)
            }
            Image(uiImage: QRCode.image(for: table.qrUrl, size: 600))
                .interpolation(.none).resizable().scaledToFit()
                .padding(8)
            Text(table.title.uppercased())
                .font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(PColor.primary)
            VStack(spacing: 2) {
                Text("Наведите камеру, закажите и оплатите — официант принесёт заказ к столу")
                Text("Камераны бағыттап, тапсырыс беріп, төлеңіз — даяшы үстелге әкеледі")
            }
            .font(.system(size: 12)).foregroundStyle(PColor.textSecondary).multilineTextAlignment(.center)
        }
        .padding(20)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Rendering

enum QRCode {
    private static let context = CIContext()

    /// Crisp QR code of `text`, about `size` points wide.
    static func image(for text: String, size: CGFloat) -> UIImage {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return UIImage() }
        let scale = max(1, (size * UIScreen.main.scale / output.extent.width).rounded(.down))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return UIImage() }
        return UIImage(cgImage: cg)
    }
}

enum QRSheet {
    /// One table's card as a PNG file, for sharing or printing.
    @MainActor
    static func png(table: DiningTable, venue: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("QR \(table.title).png")
        let renderer = ImageRenderer(content: QRCard(table: table, venue: venue).frame(width: 360))
        renderer.scale = 3
        try? renderer.uiImage?.pngData()?.write(to: url)
        return url
    }

    /// Every table on A4 pages, six cards per page, ready to print and cut.
    @MainActor
    static func pdf(tables: [DiningTable], venue: String) -> URL? {
        guard !tables.isEmpty else { return nil }
        let page = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 in points
        let columns = 2, rows = 3, margin: CGFloat = 24
        let cellW = (page.width - margin * CGFloat(columns + 1)) / CGFloat(columns)
        let cellH = (page.height - margin * CGFloat(rows + 1)) / CGFloat(rows)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("QR-коды столов.pdf")
        let data = UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
            for (index, table) in tables.enumerated() {
                let slot = index % (columns * rows)
                if slot == 0 { ctx.beginPage() }
                let renderer = ImageRenderer(content: QRCard(table: table, venue: venue).frame(width: 300))
                renderer.scale = 3
                guard let image = renderer.uiImage else { continue }
                let cell = CGRect(x: margin + CGFloat(slot % columns) * (cellW + margin),
                                  y: margin + CGFloat(slot / columns) * (cellH + margin), width: cellW, height: cellH)
                let fit = min(cell.width / image.size.width, cell.height / image.size.height)
                let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
                image.draw(in: CGRect(x: cell.midX - size.width / 2, y: cell.midY - size.height / 2,
                                      width: size.width, height: size.height))
                UIColor.lightGray.setStroke()
                let cut = UIBezierPath(rect: cell)
                cut.setLineDash([4, 4], count: 2, phase: 0)
                cut.lineWidth = 0.5
                cut.stroke()
            }
        }
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}
