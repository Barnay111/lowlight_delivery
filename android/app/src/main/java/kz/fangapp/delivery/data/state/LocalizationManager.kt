package kz.fangapp.delivery.data.state

import androidx.compose.runtime.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

enum class AppLanguage(val code: String, val title: String, val flag: String) {
    RU("ru", "Русский", "🇷🇺"),
    KK("kk", "Қазақша", "🇰🇿"),
    EN("en", "English", "🇬🇧")
}

object LocalizationManager {
    private val _currentLanguage = MutableStateFlow(AppLanguage.KK)
    val currentLanguage = _currentLanguage.asStateFlow()

    fun setLanguage(language: AppLanguage) {
        _currentLanguage.value = language
    }

    fun tr(key: String): String {
        val lang = _currentLanguage.value
        return translations[key]?.get(lang)
            ?: translations[key]?.get(AppLanguage.RU)
            ?: key
    }

    private val translations = mapOf(
        "tab_home" to mapOf(AppLanguage.RU to "Главная", AppLanguage.KK to "Басты бет", AppLanguage.EN to "Home"),
        "tab_search" to mapOf(AppLanguage.RU to "Поиск", AppLanguage.KK to "Іздеу", AppLanguage.EN to "Search"),
        "tab_favorites" to mapOf(AppLanguage.RU to "Избранное", AppLanguage.KK to "Таңдаулылар", AppLanguage.EN to "Favorites"),
        "tab_cart" to mapOf(AppLanguage.RU to "Корзина", AppLanguage.KK to "Себет", AppLanguage.EN to "Cart"),
        "tab_profile" to mapOf(AppLanguage.RU to "Профиль", AppLanguage.KK to "Профиль", AppLanguage.EN to "Profile"),

        "search_placeholder" to mapOf(
            AppLanguage.RU to "Поиск ресторанов и блюд...",
            AppLanguage.KK to "Мейрамханалар мен тағамдарды іздеу...",
            AppLanguage.EN to "Search restaurants & food..."
        ),
        "categories" to mapOf(AppLanguage.RU to "Категории", AppLanguage.KK to "Санаттар", AppLanguage.EN to "Categories"),
        "popular_restaurants" to mapOf(AppLanguage.RU to "Популярные рестораны", AppLanguage.KK to "Танымал мейрамханалар", AppLanguage.EN to "Popular Restaurants"),
        "see_all" to mapOf(AppLanguage.RU to "Все", AppLanguage.KK to "Барлығы", AppLanguage.EN to "See All"),

        "promo_discount" to mapOf(AppLanguage.RU to "Скидка 30%", AppLanguage.KK to "30% жеңілдік", AppLanguage.EN to "Get 30% OFF"),
        "promo_subtitle" to mapOf(AppLanguage.RU to "на ваш первый заказ", AppLanguage.KK to "алғашқы тапсырысыңызға", AppLanguage.EN to "on your first order"),
        "order_now" to mapOf(AppLanguage.RU to "Заказать", AppLanguage.KK to "Тапсырыс беру", AppLanguage.EN to "Order Now"),

        "filter_all" to mapOf(AppLanguage.RU to "Все", AppLanguage.KK to "Барлығы", AppLanguage.EN to "All"),
        "cuisine_all" to mapOf(AppLanguage.RU to "Все", AppLanguage.KK to "Барлығы", AppLanguage.EN to "All"),
        "cuisine_burgers" to mapOf(AppLanguage.RU to "Бургеры", AppLanguage.KK to "Бургерлер", AppLanguage.EN to "Burgers"),
        "cuisine_pizza" to mapOf(AppLanguage.RU to "Пицца", AppLanguage.KK to "Пицца", AppLanguage.EN to "Pizza"),
        "cuisine_korean" to mapOf(AppLanguage.RU to "Корейская", AppLanguage.KK to "Корей асханасы", AppLanguage.EN to "Korean"),
        "cuisine_italian" to mapOf(AppLanguage.RU to "Итальянская", AppLanguage.KK to "Италиялық", AppLanguage.EN to "Italian"),
        "cuisine_japanese" to mapOf(AppLanguage.RU to "Японская / Суши", AppLanguage.KK to "Жапон / Суши", AppLanguage.EN to "Japanese / Sushi"),
        "cuisine_asian" to mapOf(AppLanguage.RU to "Азиатская / Вок", AppLanguage.KK to "Азиялық / Вок", AppLanguage.EN to "Asian / Wok"),
        "cuisine_chicken" to mapOf(AppLanguage.RU to "Курица / Гриль", AppLanguage.KK to "Тауық / Гриль", AppLanguage.EN to "Chicken & Grill"),
        "cuisine_coffee" to mapOf(AppLanguage.RU to "Кофе", AppLanguage.KK to "Кофе", AppLanguage.EN to "Coffee"),
        "cuisine_dessert" to mapOf(AppLanguage.RU to "Десерты", AppLanguage.KK to "Тәттілер", AppLanguage.EN to "Desserts"),
        "cuisine_mexican" to mapOf(AppLanguage.RU to "Мексиканская", AppLanguage.KK to "Мексикалық", AppLanguage.EN to "Mexican"),
        "cuisine_eastern" to mapOf(AppLanguage.RU to "Восточная / Кебаб", AppLanguage.KK to "Шығыс асханасы", AppLanguage.EN to "Eastern & Kebab"),
        "cuisine_sandwiches" to mapOf(AppLanguage.RU to "Сэндвичи", AppLanguage.KK to "Сэндвичтер", AppLanguage.EN to "Sandwiches"),
        "found_places_count" to mapOf(AppLanguage.RU to "Найдено: %d", AppLanguage.KK to "%d табылды", AppLanguage.EN to "%d found"),
        "no_places_found" to mapOf(AppLanguage.RU to "Ничего не найдено", AppLanguage.KK to "Ештеңе табылмады", AppLanguage.EN to "No places found"),
        "reset_filters" to mapOf(AppLanguage.RU to "Сбросить фильтры", AppLanguage.KK to "Сүзгілерді тазарту", AppLanguage.EN to "Reset filters"),
        "filter_top_rated" to mapOf(AppLanguage.RU to "Высокий рейтинг", AppLanguage.KK to "Жоғары бағаланған", AppLanguage.EN to "Top Rated"),
        "filter_popular" to mapOf(AppLanguage.RU to "Популярные", AppLanguage.KK to "Танымалдар", AppLanguage.EN to "Popular"),
        "filter_fast_delivery" to mapOf(AppLanguage.RU to "Быстрая доставка", AppLanguage.KK to "Жылдам жеткізу", AppLanguage.EN to "Fast Delivery"),

        "menu" to mapOf(AppLanguage.RU to "Меню", AppLanguage.KK to "Мәзір", AppLanguage.EN to "Menu"),
        "reviews" to mapOf(AppLanguage.RU to "Отзывы", AppLanguage.KK to "Пікірлер", AppLanguage.EN to "Reviews"),
        "info" to mapOf(AppLanguage.RU to "Инфо", AppLanguage.KK to "Ақпарат", AppLanguage.EN to "Info"),
        "free_delivery_above" to mapOf(
            AppLanguage.RU to "Бесплатная доставка при заказе от 6 000 ₸",
            AppLanguage.KK to "6 000 ₸-дан астам тапсырысқа тегін жеткізу",
            AppLanguage.EN to "Get free delivery on orders above 6 000 ₸"
        ),
        "view_cart" to mapOf(AppLanguage.RU to "В корзину", AppLanguage.KK to "Себетке өту", AppLanguage.EN to "View Cart"),
        "items_in_cart" to mapOf(AppLanguage.RU to "позиций в корзине", AppLanguage.KK to "себеттегі тауарлар", AppLanguage.EN to "items in cart"),
        "added_to_cart" to mapOf(AppLanguage.RU to "Добавлено в корзину", AppLanguage.KK to "Себетке қосылды", AppLanguage.EN to "Added to cart"),
        "restaurant_address_title" to mapOf(AppLanguage.RU to "Адрес заведения", AppLanguage.KK to "Мекенжай", AppLanguage.EN to "Restaurant Address"),
        "restaurant_address_subtitle" to mapOf(AppLanguage.RU to "Доступна быстрая доставка до двери и самовывоз", AppLanguage.KK to "Есікке дейін жылдам жеткізу және өзіңіз алып кету бар", AppLanguage.EN to "Fast door-to-door delivery and takeout available"),
        "working_hours_title" to mapOf(AppLanguage.RU to "Время работы", AppLanguage.KK to "Жұмыс уақыты", AppLanguage.EN to "Opening Hours"),
        "working_hours_subtitle" to mapOf(AppLanguage.RU to "Приём заказов на доставку осуществляется до 23:00", AppLanguage.KK to "Жеткізуге тапсырыс қабылдау 23:00-ге дейін", AppLanguage.EN to "Accepting delivery orders until 23:00"),
        "contacts_title" to mapOf(AppLanguage.RU to "Контакты и поддержка", AppLanguage.KK to "Байланыс және қолдау", AppLanguage.EN to "Contacts & Support"),
        "contacts_subtitle" to mapOf(AppLanguage.RU to "Служба заботы о гостях и подтверждение брони", AppLanguage.KK to "Қонақтарды қолдау қызметі мен брондау", AppLanguage.EN to "Customer care & table reservations"),
        "now_open_badge" to mapOf(AppLanguage.RU to "● Открыто", AppLanguage.KK to "● Ашық", AppLanguage.EN to "● Open Now"),
        "support_badge" to mapOf(AppLanguage.RU to "Поддержка", AppLanguage.KK to "Қолдау", AppLanguage.EN to "Support"),
        "all_category" to mapOf(AppLanguage.RU to "Все", AppLanguage.KK to "Барлығы", AppLanguage.EN to "All"),
        "no_dishes_in_category" to mapOf(AppLanguage.RU to "В этой категории пока нет блюд", AppLanguage.KK to "Бұл санатта әзірге тағамдар жоқ", AppLanguage.EN to "No dishes in this category"),

        "your_cart" to mapOf(AppLanguage.RU to "Ваша корзина", AppLanguage.KK to "Сіздің себетіңіз", AppLanguage.EN to "Your Cart"),
        "edit" to mapOf(AppLanguage.RU to "Изменить", AppLanguage.KK to "Өңдеу", AppLanguage.EN to "Edit"),
        "done" to mapOf(AppLanguage.RU to "Готово", AppLanguage.KK to "Дайын", AppLanguage.EN to "Done"),
        "subtotal" to mapOf(AppLanguage.RU to "Подытог", AppLanguage.KK to "Аралық сома", AppLanguage.EN to "Subtotal"),
        "delivery_fee" to mapOf(AppLanguage.RU to "Доставка", AppLanguage.KK to "Жеткізу", AppLanguage.EN to "Delivery fee"),
        "discount" to mapOf(AppLanguage.RU to "Скидка", AppLanguage.KK to "Жеңілдік", AppLanguage.EN to "Discount"),
        "total" to mapOf(AppLanguage.RU to "Итого", AppLanguage.KK to "Барлығы", AppLanguage.EN to "Total"),
        "proceed_to_checkout" to mapOf(AppLanguage.RU to "Оформить заказ", AppLanguage.KK to "Тапсырысты ресімдеу", AppLanguage.EN to "Proceed to checkout"),
        "cart_empty_title" to mapOf(AppLanguage.RU to "Ваша корзина пуста", AppLanguage.KK to "Себетіңіз бос", AppLanguage.EN to "Your cart is empty"),
        "cart_empty_subtitle" to mapOf(
            AppLanguage.RU to "Похоже, вы ещё не добавили блюда.",
            AppLanguage.KK to "Сіз әлі ешқандай тағам қоспаған сияқтысыз.",
            AppLanguage.EN to "Looks like you haven't added any items yet."
        ),
        "restore_demo_items" to mapOf(AppLanguage.RU to "Восстановить демо-товары", AppLanguage.KK to "Демо тауарларды қайтару", AppLanguage.EN to "Restore Demo Cart Items"),

        "checkout" to mapOf(AppLanguage.RU to "Оформление заказа", AppLanguage.KK to "Тапсырысты ресімдеу", AppLanguage.EN to "Checkout"),
        "step_delivery" to mapOf(AppLanguage.RU to "Доставка", AppLanguage.KK to "Жеткізу", AppLanguage.EN to "Delivery"),
        "step_payment" to mapOf(AppLanguage.RU to "Оплата", AppLanguage.KK to "Төлем", AppLanguage.EN to "Payment"),
        "step_review" to mapOf(AppLanguage.RU to "Проверка", AppLanguage.KK to "Тексеру", AppLanguage.EN to "Review"),
        "delivery_address" to mapOf(AppLanguage.RU to "Адрес доставки", AppLanguage.KK to "Жеткізу мекенжайы", AppLanguage.EN to "Delivery address"),
        "change" to mapOf(AppLanguage.RU to "Изменить", AppLanguage.KK to "Өзгерту", AppLanguage.EN to "Change"),
        "time" to mapOf(AppLanguage.RU to "Время", AppLanguage.KK to "Уақыты", AppLanguage.EN to "Time"),
        "payment_method" to mapOf(AppLanguage.RU to "Способ оплаты", AppLanguage.KK to "Төлем әдісі", AppLanguage.EN to "Payment Method"),
        "cash_on_delivery" to mapOf(AppLanguage.RU to "Наличными при получении", AppLanguage.KK to "Қолма-қол ақшамен", AppLanguage.EN to "Cash on delivery"),
        "pay_online" to mapOf(AppLanguage.RU to "Оплата картой онлайн", AppLanguage.KK to "Картамен онлайн төлеу", AppLanguage.EN to "Pay online"),
        "place_order" to mapOf(AppLanguage.RU to "Подтвердить заказ", AppLanguage.KK to "Тапсырысты растау", AppLanguage.EN to "Place Order"),
        "placing_order" to mapOf(AppLanguage.RU to "Оформление заказа...", AppLanguage.KK to "Тапсырыс ресімделуде...", AppLanguage.EN to "Placing Order..."),

        "order_success_title" to mapOf(AppLanguage.RU to "Заказ успешно оформлен!", AppLanguage.KK to "Тапсырыс сәтті ресімделді!", AppLanguage.EN to "Order Placed Successfully!"),
        "order_id" to mapOf(AppLanguage.RU to "Номер заказа", AppLanguage.KK to "Тапсырыс нөмірі", AppLanguage.EN to "Order ID"),
        "estimated_arrival" to mapOf(AppLanguage.RU to "Ожидаемое прибытие", AppLanguage.KK to "Күтілетін уақыт", AppLanguage.EN to "Estimated Arrival"),
        "amount_paid" to mapOf(AppLanguage.RU to "К оплате", AppLanguage.KK to "Төленетін сома", AppLanguage.EN to "Amount Paid"),
        "back_to_home" to mapOf(AppLanguage.RU to "На главную", AppLanguage.KK to "Басты бетке", AppLanguage.EN to "Back to Home"),

        "app_language" to mapOf(AppLanguage.RU to "Язык приложения", AppLanguage.KK to "Қолданба тілі", AppLanguage.EN to "App Language"),
        "saved_addresses" to mapOf(AppLanguage.RU to "Мои адреса", AppLanguage.KK to "Менің мекенжайларым", AppLanguage.EN to "Saved Addresses"),
        "payment_methods" to mapOf(AppLanguage.RU to "Способы оплаты", AppLanguage.KK to "Төлем әдістері", AppLanguage.EN to "Payment Methods"),
        "order_history" to mapOf(AppLanguage.RU to "История заказов", AppLanguage.KK to "Тапсырыстар тарихы", AppLanguage.EN to "Order History"),
        "notifications" to mapOf(AppLanguage.RU to "Уведомления", AppLanguage.KK to "Хабарландырулар", AppLanguage.EN to "Notifications"),
        "help_support" to mapOf(AppLanguage.RU to "Помощь и поддержка", AppLanguage.KK to "Көмек және қолдау", AppLanguage.EN to "Help & Support"),
        "backend_connected" to mapOf(AppLanguage.RU to "Бэкенд подключен (Spring Boot)", AppLanguage.KK to "Бэкенд қосылған (Spring Boot)", AppLanguage.EN to "Backend Connected (Spring Boot)"),
        "backend_offline" to mapOf(AppLanguage.RU to "Режим: Автономный / Локальный", AppLanguage.KK to "Режим: Автономды / Жергілікті", AppLanguage.EN to "Backend Mode: Local / Standalone")
    )
}

fun tr(key: String): String = LocalizationManager.tr(key)
