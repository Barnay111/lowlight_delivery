package kz.fangapp.delivery.data.model

import kz.fangapp.delivery.data.state.AppLanguage
import kz.fangapp.delivery.data.state.LocalizationManager
import kz.fangapp.delivery.data.state.tr

// Dish personalization models
private fun localized(ru: String, kk: String, en: String): String =
    when (LocalizationManager.currentLanguage.value) {
        AppLanguage.RU -> ru
        AppLanguage.KK -> kk
        AppLanguage.EN -> en
    }

data class DishOption(
    val id: String,
    val ru: String,
    val kk: String,
    val en: String,
    /** Surcharge in tenge (0 = free) */
    val price: Double = 0.0
) {
    val name: String get() = localized(ru, kk, en)
}

sealed class Kind {
    /** Pick exactly one (radio) */
    object Single : Kind()
    /** Pick up to [max] (checkboxes) */
    data class Multiple(val max: Int) : Kind()
    /** Remove ingredients (checkboxes, shown as "без …") */
    object Remove : Kind()
}

data class DishOptionGroup(
    val id: String,
    val ru: String,
    val kk: String,
    val en: String,
    val kind: Kind,
    val isRequired: Boolean,
    val options: List<DishOption>
) {
    val title: String get() = localized(ru, kk, en)

    val maxSelection: Int
        get() = when (kind) {
            Kind.Single -> 1
            is Kind.Multiple -> kind.max
            Kind.Remove -> options.size
        }

    val hint: String
        get() = when (kind) {
            Kind.Single -> tr("options_pick_one")
            is Kind.Multiple -> String.format(tr("options_pick_up_to"), kind.max)
            Kind.Remove -> tr("options_remove_hint")
        }
}

/** What ended up in the cart */
data class SelectedDishOption(
    val groupId: String,
    val optionId: String,
    val name: String,
    val price: Double,
    val isRemoval: Boolean
) {
    val displayName: String
        get() = when {
            isRemoval -> "${tr("option_without")} ${name.lowercase()}"
            price > 0 -> "+ $name"
            else -> name
        }
}

/** Until the backend sends real modifiers, every dish gets the options of its category. */
object DishOptionsCatalog {
    fun groups(item: FoodMenuItem): List<DishOptionGroup> =
        if (!item.optionsEnabled) emptyList() else byCategory[item.categoryId] ?: emptyList()

    /** Default choice for the quick "+" button: first option of each required group */
    fun defaultSelection(item: FoodMenuItem): List<SelectedDishOption> =
        groups(item).filter { it.isRequired }.mapNotNull { g -> g.options.firstOrNull()?.let { select(it, g) } }

    /** Popular combination for the "Quick personalization" card */
    fun popularPreset(item: FoodMenuItem): Map<String, Set<String>> {
        val preset = mutableMapOf<String, Set<String>>()
        for (group in groups(item)) {
            when {
                group.kind == Kind.Single && group.isRequired ->
                    group.options.firstOrNull()?.let { preset[group.id] = setOf(it.id) }
                group.kind is Kind.Multiple ->
                    group.options.firstOrNull()?.let { preset[group.id] = setOf(it.id) }
            }
        }
        return preset
    }

    fun select(option: DishOption, group: DishOptionGroup) = SelectedDishOption(
        groupId = group.id, optionId = option.id, name = option.name,
        price = option.price, isRemoval = group.kind == Kind.Remove
    )

    private val byCategory: Map<String, List<DishOptionGroup>> = mapOf(
        "cat_burger" to listOf(
            DishOptionGroup("size", "Размер", "Өлшемі", "Size", Kind.Single, isRequired = true, options = listOf(
                DishOption("single", "Стандартный", "Стандартты", "Regular"),
                DishOption("double", "Двойная котлета", "Қос котлет", "Double patty", 900.0)
            )),
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(4), isRequired = false, options = listOf(
                DishOption("cheese", "Сыр чеддер", "Чеддер ірімшігі", "Cheddar cheese", 300.0),
                DishOption("bacon", "Бекон", "Бекон", "Bacon", 450.0),
                DishOption("jalapeno", "Халапеньо", "Халапеньо", "Jalapeño", 200.0),
                DishOption("sauce", "Дополнительный соус", "Қосымша соус", "Extra sauce", 250.0)
            )),
            DishOptionGroup("remove", "Убрать", "Алып тастау", "Remove", Kind.Remove, isRequired = false, options = listOf(
                DishOption("onion", "Лук", "Пияз", "Onion"),
                DishOption("pickles", "Огурцы", "Қияр", "Pickles"),
                DishOption("sauce", "Соус", "Соус", "Sauce")
            ))
        ),
        "cat_pizza" to listOf(
            DishOptionGroup("size", "Размер", "Өлшемі", "Size", Kind.Single, isRequired = true, options = listOf(
                DishOption("25", "25 см", "25 см", "25 cm"),
                DishOption("30", "30 см", "30 см", "30 cm", 900.0),
                DishOption("35", "35 см", "35 см", "35 cm", 1700.0)
            )),
            DishOptionGroup("dough", "Тесто", "Қамыр", "Crust", Kind.Single, isRequired = true, options = listOf(
                DishOption("classic", "Традиционное", "Дәстүрлі", "Classic"),
                DishOption("thin", "Тонкое", "Жұқа", "Thin")
            )),
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(3), isRequired = false, options = listOf(
                DishOption("crust", "Сырный бортик", "Ірімшікті жиек", "Cheese crust", 700.0),
                DishOption("mozzarella", "Моцарелла", "Моцарелла", "Mozzarella", 500.0),
                DishOption("pepperoni", "Пепперони", "Пепперони", "Pepperoni", 600.0)
            ))
        ),
        "cat_soup" to listOf(
            DishOptionGroup("portion", "Порция", "Порция", "Portion", Kind.Single, isRequired = true, options = listOf(
                DishOption("regular", "Стандартная", "Стандартты", "Regular"),
                DishOption("large", "Большая", "Үлкен", "Large", 600.0)
            )),
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(3), isRequired = false, options = listOf(
                DishOption("bread", "Хлеб", "Нан", "Bread", 150.0),
                DishOption("sourcream", "Сметана", "Қаймақ", "Sour cream", 200.0),
                DishOption("greens", "Зелень", "Көк шөп", "Herbs")
            ))
        ),
        "cat_breakfast" to listOf(
            DishOptionGroup("drink", "Напиток к завтраку", "Таңғы асқа сусын", "Breakfast drink", Kind.Single, isRequired = true, options = listOf(
                DishOption("none", "Без напитка", "Сусынсыз", "No drink"),
                DishOption("tea", "Чай", "Шай", "Tea", 400.0),
                DishOption("americano", "Американо", "Американо", "Americano", 600.0),
                DishOption("cappuccino", "Капучино", "Капучино", "Cappuccino", 800.0)
            )),
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(2), isRequired = false, options = listOf(
                DishOption("egg", "Яйцо", "Жұмыртқа", "Egg", 250.0),
                DishOption("bacon", "Бекон", "Бекон", "Bacon", 450.0)
            ))
        ),
        "cat_snacks" to listOf(
            DishOptionGroup("size", "Порция", "Порция", "Portion", Kind.Single, isRequired = true, options = listOf(
                DishOption("regular", "Стандартная", "Стандартты", "Regular"),
                DishOption("large", "Большая", "Үлкен", "Large", 500.0)
            )),
            DishOptionGroup("sauce", "Соусы", "Соустар", "Sauces", Kind.Multiple(2), isRequired = false, options = listOf(
                DishOption("cheese", "Сырный", "Ірімшікті", "Cheese", 250.0),
                DishOption("bbq", "Барбекю", "Барбекю", "BBQ", 250.0),
                DishOption("garlic", "Чесночный", "Сарымсақты", "Garlic", 250.0),
                DishOption("sweetsour", "Кисло-сладкий", "Қышқыл-тәтті", "Sweet & sour", 250.0)
            ))
        ),
        "cat_wrap" to listOf(
            DishOptionGroup("spicy", "Острота", "Ащылығы", "Spiciness", Kind.Single, isRequired = true, options = listOf(
                DishOption("mild", "Неострый", "Ащы емес", "Mild"),
                DishOption("hot", "Острый", "Ащы", "Hot")
            )),
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(2), isRequired = false, options = listOf(
                DishOption("cheese", "Сыр", "Ірімшік", "Cheese", 300.0),
                DishOption("jalapeno", "Халапеньо", "Халапеньо", "Jalapeño", 200.0)
            )),
            DishOptionGroup("remove", "Убрать", "Алып тастау", "Remove", Kind.Remove, isRequired = false, options = listOf(
                DishOption("onion", "Лук", "Пияз", "Onion"),
                DishOption("sauce", "Соус", "Соус", "Sauce")
            ))
        ),
        "cat_dessert" to listOf(
            DishOptionGroup("extra", "Добавить", "Қосу", "Add extra", Kind.Multiple(2), isRequired = false, options = listOf(
                DishOption("icecream", "Шарик мороженого", "Балмұздақ шары", "Scoop of ice cream", 400.0),
                DishOption("topping", "Топпинг", "Топпинг", "Topping", 200.0)
            ))
        ),
        "cat_drinks" to listOf(
            DishOptionGroup("volume", "Объём", "Көлемі", "Size", Kind.Single, isRequired = true, options = listOf(
                DishOption("s", "0,3 л", "0,3 л", "0.3 L"),
                DishOption("m", "0,5 л", "0,5 л", "0.5 L", 300.0),
                DishOption("l", "1 л", "1 л", "1 L", 700.0)
            )),
            DishOptionGroup("ice", "Лёд", "Мұз", "Ice", Kind.Single, isRequired = true, options = listOf(
                DishOption("with", "Со льдом", "Мұзбен", "With ice"),
                DishOption("without", "Без льда", "Мұзсыз", "No ice")
            ))
        )
    )
}
