import Foundation

// MARK: - Dish personalization models
struct DishOption: Identifiable, Hashable {
    let id: String
    let ru: String
    let kk: String
    let en: String
    /// Surcharge in tenge (0 = free)
    var price: Double = 0

    var name: String { localized(ru, kk, en) }
}

struct DishOptionGroup: Identifiable, Hashable {
    enum Kind: Hashable {
        /// Pick exactly one (radio)
        case single
        /// Pick up to `max` (checkboxes)
        case multiple(max: Int)
        /// Remove ingredients (checkboxes, shown as "без …")
        case remove
    }

    let id: String
    let ru: String
    let kk: String
    let en: String
    let kind: Kind
    let isRequired: Bool
    let options: [DishOption]

    var title: String { localized(ru, kk, en) }

    var maxSelection: Int {
        switch kind {
        case .single: return 1
        case .multiple(let max): return max
        case .remove: return options.count
        }
    }

    var hint: String {
        switch kind {
        case .single: return tr("options_pick_one")
        case .multiple(let max): return String(format: tr("options_pick_up_to"), max)
        case .remove: return tr("options_remove_hint")
        }
    }
}

/// What ended up in the cart
struct SelectedDishOption: Hashable, Codable {
    let groupId: String
    let optionId: String
    let name: String
    /// Price of one portion of the option
    let price: Double
    let isRemoval: Bool
    /// How many of this option (e.g. 2 × sauce); always 1 for size / removals
    var quantity: Int = 1

    var totalPrice: Double { price * Double(quantity) }

    var displayName: String {
        if isRemoval { return "\(tr("option_without")) \(name.lowercased())" }
        let label = quantity > 1 ? "\(quantity)× \(name)" : name
        return price > 0 ? "+ \(label)" : label
    }
}

private func localized(_ ru: String, _ kk: String, _ en: String) -> String {
    switch LocalizationManager.shared.currentLanguage {
    case .ru: return ru
    case .kk: return kk
    case .en: return en
    }
}

// MARK: - Options per menu category
/// Until the backend sends real modifiers, every dish gets the options of its category.
enum DishOptionsCatalog {
    static func groups(for item: FoodMenuItem) -> [DishOptionGroup] {
        !item.optionsEnabled ? [] : (byCategory[item.categoryId] ?? [])
    }

    /// Default choice for the quick "+" button: first option of each required group
    static func defaultSelection(for item: FoodMenuItem) -> [SelectedDishOption] {
        groups(for: item).filter(\.isRequired).compactMap { group in
            group.options.first.map { select($0, in: group) }
        }
    }

    /// Popular combination for the "Quick personalization" card
    static func popularPreset(for item: FoodMenuItem) -> [String: Set<String>] {
        var preset: [String: Set<String>] = [:]
        for group in groups(for: item) {
            switch group.kind {
            case .single where group.isRequired:
                if let first = group.options.first { preset[group.id] = [first.id] }
            case .multiple:
                if let firstPaid = group.options.first { preset[group.id] = [firstPaid.id] }
            default:
                break
            }
        }
        return preset
    }

    static func select(_ option: DishOption, in group: DishOptionGroup, quantity: Int = 1) -> SelectedDishOption {
        SelectedDishOption(groupId: group.id, optionId: option.id, name: option.name,
                           price: option.price, isRemoval: group.kind == .remove, quantity: quantity)
    }

    private static let byCategory: [String: [DishOptionGroup]] = [
        "cat_burger": [
            DishOptionGroup(id: "size", ru: "Размер", kk: "Өлшемі", en: "Size", kind: .single, isRequired: true, options: [
                DishOption(id: "single", ru: "Стандартный", kk: "Стандартты", en: "Regular"),
                DishOption(id: "double", ru: "Двойная котлета", kk: "Қос котлет", en: "Double patty", price: 900)
            ]),
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 4), isRequired: false, options: [
                DishOption(id: "cheese", ru: "Сыр чеддер", kk: "Чеддер ірімшігі", en: "Cheddar cheese", price: 300),
                DishOption(id: "bacon", ru: "Бекон", kk: "Бекон", en: "Bacon", price: 450),
                DishOption(id: "jalapeno", ru: "Халапеньо", kk: "Халапеньо", en: "Jalapeño", price: 200),
                DishOption(id: "sauce", ru: "Дополнительный соус", kk: "Қосымша соус", en: "Extra sauce", price: 250)
            ]),
            DishOptionGroup(id: "remove", ru: "Убрать", kk: "Алып тастау", en: "Remove", kind: .remove, isRequired: false, options: [
                DishOption(id: "onion", ru: "Лук", kk: "Пияз", en: "Onion"),
                DishOption(id: "pickles", ru: "Огурцы", kk: "Қияр", en: "Pickles"),
                DishOption(id: "sauce", ru: "Соус", kk: "Соус", en: "Sauce")
            ])
        ],
        "cat_pizza": [
            DishOptionGroup(id: "size", ru: "Размер", kk: "Өлшемі", en: "Size", kind: .single, isRequired: true, options: [
                DishOption(id: "25", ru: "25 см", kk: "25 см", en: "25 cm"),
                DishOption(id: "30", ru: "30 см", kk: "30 см", en: "30 cm", price: 900),
                DishOption(id: "35", ru: "35 см", kk: "35 см", en: "35 cm", price: 1700)
            ]),
            DishOptionGroup(id: "dough", ru: "Тесто", kk: "Қамыр", en: "Crust", kind: .single, isRequired: true, options: [
                DishOption(id: "classic", ru: "Традиционное", kk: "Дәстүрлі", en: "Classic"),
                DishOption(id: "thin", ru: "Тонкое", kk: "Жұқа", en: "Thin")
            ]),
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 3), isRequired: false, options: [
                DishOption(id: "crust", ru: "Сырный бортик", kk: "Ірімшікті жиек", en: "Cheese crust", price: 700),
                DishOption(id: "mozzarella", ru: "Моцарелла", kk: "Моцарелла", en: "Mozzarella", price: 500),
                DishOption(id: "pepperoni", ru: "Пепперони", kk: "Пепперони", en: "Pepperoni", price: 600)
            ])
        ],
        "cat_soup": [
            DishOptionGroup(id: "portion", ru: "Порция", kk: "Порция", en: "Portion", kind: .single, isRequired: true, options: [
                DishOption(id: "regular", ru: "Стандартная", kk: "Стандартты", en: "Regular"),
                DishOption(id: "large", ru: "Большая", kk: "Үлкен", en: "Large", price: 600)
            ]),
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 3), isRequired: false, options: [
                DishOption(id: "bread", ru: "Хлеб", kk: "Нан", en: "Bread", price: 150),
                DishOption(id: "sourcream", ru: "Сметана", kk: "Қаймақ", en: "Sour cream", price: 200),
                DishOption(id: "greens", ru: "Зелень", kk: "Көк шөп", en: "Herbs")
            ])
        ],
        "cat_breakfast": [
            DishOptionGroup(id: "drink", ru: "Напиток к завтраку", kk: "Таңғы асқа сусын", en: "Breakfast drink", kind: .single, isRequired: true, options: [
                DishOption(id: "none", ru: "Без напитка", kk: "Сусынсыз", en: "No drink"),
                DishOption(id: "tea", ru: "Чай", kk: "Шай", en: "Tea", price: 400),
                DishOption(id: "americano", ru: "Американо", kk: "Американо", en: "Americano", price: 600),
                DishOption(id: "cappuccino", ru: "Капучино", kk: "Капучино", en: "Cappuccino", price: 800)
            ]),
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 2), isRequired: false, options: [
                DishOption(id: "egg", ru: "Яйцо", kk: "Жұмыртқа", en: "Egg", price: 250),
                DishOption(id: "bacon", ru: "Бекон", kk: "Бекон", en: "Bacon", price: 450)
            ])
        ],
        "cat_snacks": [
            DishOptionGroup(id: "size", ru: "Порция", kk: "Порция", en: "Portion", kind: .single, isRequired: true, options: [
                DishOption(id: "regular", ru: "Стандартная", kk: "Стандартты", en: "Regular"),
                DishOption(id: "large", ru: "Большая", kk: "Үлкен", en: "Large", price: 500)
            ]),
            DishOptionGroup(id: "sauce", ru: "Соусы", kk: "Соустар", en: "Sauces", kind: .multiple(max: 2), isRequired: false, options: [
                DishOption(id: "cheese", ru: "Сырный", kk: "Ірімшікті", en: "Cheese", price: 250),
                DishOption(id: "bbq", ru: "Барбекю", kk: "Барбекю", en: "BBQ", price: 250),
                DishOption(id: "garlic", ru: "Чесночный", kk: "Сарымсақты", en: "Garlic", price: 250),
                DishOption(id: "sweetsour", ru: "Кисло-сладкий", kk: "Қышқыл-тәтті", en: "Sweet & sour", price: 250)
            ])
        ],
        "cat_wrap": [
            DishOptionGroup(id: "spicy", ru: "Острота", kk: "Ащылығы", en: "Spiciness", kind: .single, isRequired: true, options: [
                DishOption(id: "mild", ru: "Неострый", kk: "Ащы емес", en: "Mild"),
                DishOption(id: "hot", ru: "Острый", kk: "Ащы", en: "Hot")
            ]),
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 2), isRequired: false, options: [
                DishOption(id: "cheese", ru: "Сыр", kk: "Ірімшік", en: "Cheese", price: 300),
                DishOption(id: "jalapeno", ru: "Халапеньо", kk: "Халапеньо", en: "Jalapeño", price: 200)
            ]),
            DishOptionGroup(id: "remove", ru: "Убрать", kk: "Алып тастау", en: "Remove", kind: .remove, isRequired: false, options: [
                DishOption(id: "onion", ru: "Лук", kk: "Пияз", en: "Onion"),
                DishOption(id: "sauce", ru: "Соус", kk: "Соус", en: "Sauce")
            ])
        ],
        "cat_dessert": [
            DishOptionGroup(id: "extra", ru: "Добавить", kk: "Қосу", en: "Add extra", kind: .multiple(max: 2), isRequired: false, options: [
                DishOption(id: "icecream", ru: "Шарик мороженого", kk: "Балмұздақ шары", en: "Scoop of ice cream", price: 400),
                DishOption(id: "topping", ru: "Топпинг", kk: "Топпинг", en: "Topping", price: 200)
            ])
        ],
        "cat_drinks": [
            DishOptionGroup(id: "volume", ru: "Объём", kk: "Көлемі", en: "Size", kind: .single, isRequired: true, options: [
                DishOption(id: "s", ru: "0,3 л", kk: "0,3 л", en: "0.3 L"),
                DishOption(id: "m", ru: "0,5 л", kk: "0,5 л", en: "0.5 L", price: 300),
                DishOption(id: "l", ru: "1 л", kk: "1 л", en: "1 L", price: 700)
            ]),
            DishOptionGroup(id: "ice", ru: "Лёд", kk: "Мұз", en: "Ice", kind: .single, isRequired: true, options: [
                DishOption(id: "with", ru: "Со льдом", kk: "Мұзбен", en: "With ice"),
                DishOption(id: "without", ru: "Без льда", kk: "Мұзсыз", en: "No ice")
            ])
        ]
    ]
}
