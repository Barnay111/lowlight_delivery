import SwiftUI

struct MenuEditorView: View {
    @EnvironmentObject private var menu: MenuStore
    @State private var editing: EditTarget?
    @State private var categoryPrompt: CategoryPrompt?
    @State private var categoryName = ""
    @State private var search = ""

    enum EditTarget: Identifiable {
        case new(categoryId: String?)
        case existing(MenuItem)
        var id: String {
            switch self {
            case .new(let c): return "new-\(c ?? "")"
            case .existing(let item): return item.id
            }
        }
    }

    struct CategoryPrompt: Identifiable {
        let id = UUID()
        var category: MenuCategory?
    }

    var body: some View {
        NavigationStack {
            List {
                if menu.categories.isEmpty && menu.items.isEmpty && !menu.loading {
                    Section {
                        Text("Меню пустое. Создайте категорию, например «Бургеры», и добавьте в неё блюда.")
                            .foregroundStyle(PColor.textSecondary)
                    }
                }
                ForEach(menu.categories) { category in
                    let items = filtered(menu.items(in: category))
                    if search.isEmpty || !items.isEmpty {
                        Section {
                            ForEach(items) { item in row(item) }
                            if search.isEmpty {
                                Button {
                                    editing = .new(categoryId: category.id)
                                } label: {
                                    Label("Добавить блюдо", systemImage: "plus")
                                }
                            }
                        } header: {
                            categoryHeader(category, count: menu.items(in: category).count)
                        }
                    }
                }
                let loose = filtered(menu.uncategorized)
                if !loose.isEmpty {
                    Section("Без категории") { ForEach(loose) { item in row(item) } }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $search, prompt: "Поиск по меню")
            .navigationTitle("Меню")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { editing = .new(categoryId: menu.categories.first?.id) } label: {
                            Label("Блюдо", systemImage: "fork.knife")
                        }
                        Button { categoryName = ""; categoryPrompt = CategoryPrompt(category: nil) } label: {
                            Label("Категорию", systemImage: "folder.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill").font(.system(size: 22))
                    }
                }
            }
            .overlay { if menu.loading && menu.items.isEmpty { ProgressView() } }
            .task { if menu.items.isEmpty { await menu.load() } }
            .refreshable { await menu.load() }
            .sheet(item: $editing) { target in
                switch target {
                case .new(let categoryId): ItemEditorView(item: nil, defaultCategoryId: categoryId)
                case .existing(let item): ItemEditorView(item: item, defaultCategoryId: item.categoryId)
                }
            }
            .alert(categoryPrompt?.category == nil ? "Новая категория" : "Переименовать категорию",
                   isPresented: Binding(get: { categoryPrompt != nil }, set: { if !$0 { categoryPrompt = nil } })) {
                TextField("Название", text: $categoryName)
                Button("Сохранить") {
                    let id = categoryPrompt?.category?.id
                    let name = categoryName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { Task { await menu.saveCategory(id: id, name: name) } }
                }
                Button("Отмена", role: .cancel) {}
            }
            .alert("Ошибка", isPresented: Binding(get: { menu.error != nil }, set: { if !$0 { menu.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(menu.error ?? "") }
        }
    }

    private func filtered(_ items: [MenuItem]) -> [MenuItem] {
        search.isEmpty ? items : items.filter { $0.title.localizedCaseInsensitiveContains(search) }
    }

    private func categoryHeader(_ category: MenuCategory, count: Int) -> some View {
        HStack {
            Text("\(category.title) · \(count)")
            Spacer()
            Menu {
                Button { categoryName = category.title; categoryPrompt = CategoryPrompt(category: category) } label: {
                    Label("Переименовать", systemImage: "pencil")
                }
                Button(role: .destructive) { Task { await menu.deleteCategory(category) } } label: {
                    Label("Удалить категорию", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 17))
            }
        }
    }

    private func row(_ item: MenuItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(item.stopList ? PColor.textSecondary : PColor.text)
                    .strikethrough(item.stopList)
                HStack(spacing: 6) {
                    Text(Money.tenge(item.price)).font(.system(size: 14)).foregroundStyle(PColor.textSecondary)
                    if item.stopList {
                        Text("стоп-лист").font(.system(size: 12, weight: .semibold)).foregroundStyle(PColor.red)
                    }
                }
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { !item.stopList },
                set: { _ in Task { await menu.toggleStopList(item) } }
            ))
            .labelsHidden()
            .tint(PColor.green)
        }
        .contentShape(Rectangle())
        .onTapGesture { editing = .existing(item) }
        .swipeActions {
            Button(role: .destructive) { Task { await menu.delete(item) } } label: { Label("Удалить", systemImage: "trash") }
        }
    }
}

struct ItemEditorView: View {
    @EnvironmentObject private var menu: MenuStore
    @Environment(\.dismiss) private var dismiss

    let item: MenuItem?
    @State private var nameRu: String
    @State private var nameKk: String
    @State private var descriptionRu: String
    @State private var price: String
    @State private var categoryId: String?
    @State private var inStock: Bool
    @State private var popular: Bool
    @State private var saving = false

    init(item: MenuItem?, defaultCategoryId: String?) {
        self.item = item
        _nameRu = State(initialValue: item?.nameRu ?? "")
        _nameKk = State(initialValue: item?.nameKk ?? "")
        _descriptionRu = State(initialValue: item?.descriptionRu ?? "")
        _price = State(initialValue: item.map { String(Int($0.price)) } ?? "")
        _categoryId = State(initialValue: defaultCategoryId)
        _inStock = State(initialValue: !(item?.stopList ?? false))
        _popular = State(initialValue: item?.popular ?? false)
    }

    private var priceValue: Double? { Double(price.filter(\.isNumber)) }
    private var canSave: Bool { !nameRu.trimmingCharacters(in: .whitespaces).isEmpty && priceValue != nil && !saving }

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") {
                    TextField("На русском", text: $nameRu)
                    TextField("На казахском", text: $nameKk)
                }
                Section("Описание") {
                    TextField("Состав, вес, объём", text: $descriptionRu, axis: .vertical).lineLimit(2...5)
                }
                Section("Цена и категория") {
                    HStack {
                        TextField("Цена", text: $price).keyboardType(.numberPad)
                        Text("₸").foregroundStyle(PColor.textSecondary)
                    }
                    Picker("Категория", selection: $categoryId) {
                        Text("Без категории").tag(String?.none)
                        ForEach(menu.categories) { Text($0.title).tag(Optional($0.id)) }
                    }
                }
                Section {
                    Toggle("В наличии", isOn: $inStock).tint(PColor.green)
                    Toggle("Популярное", isOn: $popular).tint(PColor.primary)
                } footer: {
                    Text("Блюдо не в наличии попадает в стоп-лист: клиенты видят его, но не могут заказать.")
                }
                if let item {
                    Section {
                        Button("Удалить блюдо", role: .destructive) {
                            Task { await menu.delete(item); dismiss() }
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "Новое блюдо" : "Блюдо")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { Task { await save() } }.disabled(!canSave)
                }
            }
        }
    }

    private func save() async {
        guard let priceValue else { return }
        saving = true
        defer { saving = false }
        var body = item.map(MenuItemUpsert.init) ?? MenuItemUpsert(MenuItem(
            id: "", price: priceValue, available: true, popular: false, stopList: false))
        body.nameRu = nameRu.trimmingCharacters(in: .whitespaces)
        body.nameKk = nameKk.isEmpty ? nil : nameKk
        body.descriptionRu = descriptionRu.isEmpty ? nil : descriptionRu
        body.price = priceValue
        body.categoryId = categoryId
        body.stopList = !inStock
        body.popular = popular
        if await menu.save(id: item?.id, body) { dismiss() }
    }
}
