import Foundation
import SwiftUI
import Combine

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru = "ru"
    case kk = "kk"
    case en = "en"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .ru: return "Русский"
        case .kk: return "Қазақша"
        case .en: return "English"
        }
    }
    
    var flag: String {
        switch self {
        case .ru: return "🇷🇺"
        case .kk: return "🇰🇿"
        case .en: return "🇬🇧"
        }
    }
}

final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @AppStorage("selected_app_language") var selectedLanguageRaw: String = AppLanguage.ru.rawValue {
        didSet {
            currentLanguage = AppLanguage(rawValue: selectedLanguageRaw) ?? .ru
        }
    }
    
    @Published var currentLanguage: AppLanguage = .ru
    
    init() {
        if let lang = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "selected_app_language") ?? "ru") {
            self.currentLanguage = lang
        } else {
            self.currentLanguage = .ru
        }
    }
    
    func setLanguage(_ lang: AppLanguage) {
        withAnimation(.easeInOut(duration: 0.2)) {
            self.currentLanguage = lang
            self.selectedLanguageRaw = lang.rawValue
        }
    }
    
    func tr(_ key: String) -> String {
        LocalizationDictionary.translations[key]?[currentLanguage] ??
        LocalizationDictionary.translations[key]?[.ru] ??
        key
    }
}

// MARK: - Comprehensive Translations Dictionary
enum LocalizationDictionary {
    static let translations: [String: [AppLanguage: String]] = [
        // Tabs
        "tab_home": [
            .ru: "Главная",
            .kk: "Басты бет",
            .en: "Home"
        ],
        "tab_search": [
            .ru: "Поиск",
            .kk: "Іздеу",
            .en: "Search"
        ],
        "tab_favorites": [
            .ru: "Избранное",
            .kk: "Таңдаулылар",
            .en: "Favorites"
        ],
        "tab_cart": [
            .ru: "Корзина",
            .kk: "Себет",
            .en: "Cart"
        ],
        "tab_profile": [
            .ru: "Профиль",
            .kk: "Профиль",
            .en: "Profile"
        ],
        
        // Search & Headers
        "search_placeholder": [
            .ru: "Поиск ресторанов и блюд...",
            .kk: "Мейрамханалар мен тағамдарды іздеу...",
            .en: "Search restaurants & food..."
        ],
        "categories": [
            .ru: "Категории",
            .kk: "Санаттар",
            .en: "Categories"
        ],
        "popular_restaurants": [
            .ru: "Популярные рестораны",
            .kk: "Танымал мейрамханалар",
            .en: "Popular Restaurants"
        ],
        "see_all": [
            .ru: "Все",
            .kk: "Барлығы",
            .en: "See All"
        ],
        
        // Promo Banner
        "promo_discount": [
            .ru: "Скидка 30%",
            .kk: "30% жеңілдік",
            .en: "Get 30% OFF"
        ],
        "promo_subtitle": [
            .ru: "на ваш первый заказ",
            .kk: "алғашқы тапсырысыңызға",
            .en: "on your first order"
        ],
        "order_now": [
            .ru: "Заказать",
            .kk: "Тапсырыс беру",
            .en: "Order Now"
        ],
        
        // Filter Chips
        "filter_all": [
            .ru: "Все",
            .kk: "Барлығы",
            .en: "All"
        ],
        "cuisine_all": [
            .ru: "Все",
            .kk: "Барлығы",
            .en: "All"
        ],
        "cuisine_burgers": [
            .ru: "Бургеры",
            .kk: "Бургерлер",
            .en: "Burgers"
        ],
        "cuisine_pizza": [
            .ru: "Пицца",
            .kk: "Пицца",
            .en: "Pizza"
        ],
        "cuisine_korean": [
            .ru: "Корейская",
            .kk: "Корей асханасы",
            .en: "Korean"
        ],
        "cuisine_italian": [
            .ru: "Итальянская",
            .kk: "Италиялық",
            .en: "Italian"
        ],
        "cuisine_japanese": [
            .ru: "Японская / Суши",
            .kk: "Жапон / Суши",
            .en: "Japanese / Sushi"
        ],
        "cuisine_asian": [
            .ru: "Азиатская / Вок",
            .kk: "Азиялық / Вок",
            .en: "Asian / Wok"
        ],
        "cuisine_chicken": [
            .ru: "Курица / Гриль",
            .kk: "Тауық / Гриль",
            .en: "Chicken & Grill"
        ],
        "cuisine_coffee": [
            .ru: "Кофе",
            .kk: "Кофе",
            .en: "Coffee"
        ],
        "cuisine_dessert": [
            .ru: "Десерты",
            .kk: "Тәттілер",
            .en: "Desserts"
        ],
        "cuisine_mexican": [
            .ru: "Мексиканская",
            .kk: "Мексикалық",
            .en: "Mexican"
        ],
        "cuisine_eastern": [
            .ru: "Восточная / Кебаб",
            .kk: "Шығыс асханасы",
            .en: "Eastern & Kebab"
        ],
        "cuisine_sandwiches": [
            .ru: "Сэндвичи",
            .kk: "Сэндвичтер",
            .en: "Sandwiches"
        ],
        "found_places_count": [
            .ru: "Найдено: %d",
            .kk: "%d табылды",
            .en: "%d found"
        ],
        "no_places_found": [
            .ru: "Ничего не найдено",
            .kk: "Ештеңе табылмады",
            .en: "No places found"
        ],
        "reset_filters": [
            .ru: "Сбросить фильтры",
            .kk: "Сүзгілерді тазарту",
            .en: "Reset filters"
        ],
        "filter_top_rated": [
            .ru: "Высокий рейтинг",
            .kk: "Жоғары бағаланған",
            .en: "Top Rated"
        ],
        "filter_popular": [
            .ru: "Популярные",
            .kk: "Танымалдар",
            .en: "Popular"
        ],
        "filter_fast_delivery": [
            .ru: "Быстрая доставка",
            .kk: "Жылдам жеткізу",
            .en: "Fast Delivery"
        ],
        
        // Restaurant Details
        "menu": [
            .ru: "Меню",
            .kk: "Мәзір",
            .en: "Menu"
        ],
        "reviews": [
            .ru: "Отзывы",
            .kk: "Пікірлер",
            .en: "Reviews"
        ],
        "info": [
            .ru: "Инфо",
            .kk: "Ақпарат",
            .en: "Info"
        ],
        "free_delivery_above": [
            .ru: "Бесплатная доставка при заказе от 6 000 ₸",
            .kk: "6 000 ₸-дан астам тапсырысқа тегін жеткізу",
            .en: "Get free delivery on orders above 6 000 ₸"
        ],
        "view_cart": [
            .ru: "В корзину",
            .kk: "Себетке өту",
            .en: "View Cart"
        ],
        "items_in_cart": [
            .ru: "позиций в корзине",
            .kk: "себеттегі тауарлар",
            .en: "items in cart"
        ],
        "added_to_cart": [
            .ru: "Добавлено в корзину",
            .kk: "Себетке қосылды",
            .en: "Added to cart"
        ],
        "restaurant_address_title": [
            .ru: "Адрес заведения",
            .kk: "Мекенжай",
            .en: "Restaurant Address"
        ],
        "restaurant_address_subtitle": [
            .ru: "Доступна быстрая доставка до двери и самовывоз",
            .kk: "Есікке дейін жылдам жеткізу және өзіңіз алып кету бар",
            .en: "Fast door-to-door delivery and takeout available"
        ],
        "working_hours_title": [
            .ru: "Время работы",
            .kk: "Жұмыс уақыты",
            .en: "Opening Hours"
        ],
        "working_hours_subtitle": [
            .ru: "Приём заказов на доставку осуществляется до 23:00",
            .kk: "Жеткізуге тапсырыс қабылдау 23:00-ге дейін",
            .en: "Accepting delivery orders until 23:00"
        ],
        "contacts_title": [
            .ru: "Контакты и поддержка",
            .kk: "Байланыс және қолдау",
            .en: "Contacts & Support"
        ],
        "contacts_subtitle": [
            .ru: "Служба заботы о гостях и подтверждение брони",
            .kk: "Қонақтарды қолдау қызметі мен брондау",
            .en: "Customer care & table reservations"
        ],
        "now_open_badge": [
            .ru: "● Открыто",
            .kk: "● Ашық",
            .en: "● Open Now"
        ],
        "support_badge": [
            .ru: "Поддержка",
            .kk: "Қолдау",
            .en: "Support"
        ],
        "all_category": [
            .ru: "Все",
            .kk: "Барлығы",
            .en: "All"
        ],
        "no_dishes_in_category": [
            .ru: "В этой категории пока нет блюд",
            .kk: "Бұл санатта әзірге тағамдар жоқ",
            .en: "No dishes in this category"
        ],
        
        // Cart Screen
        "your_cart": [
            .ru: "Ваша корзина",
            .kk: "Сіздің себетіңіз",
            .en: "Your Cart"
        ],
        "edit": [
            .ru: "Изменить",
            .kk: "Өңдеу",
            .en: "Edit"
        ],
        "done": [
            .ru: "Готово",
            .kk: "Дайын",
            .en: "Done"
        ],
        "subtotal": [
            .ru: "Подытог",
            .kk: "Аралық сома",
            .en: "Subtotal"
        ],
        "delivery_fee": [
            .ru: "Доставка",
            .kk: "Жеткізу",
            .en: "Delivery fee"
        ],
        "discount": [
            .ru: "Скидка",
            .kk: "Жеңілдік",
            .en: "Discount"
        ],
        "total": [
            .ru: "Итого",
            .kk: "Барлығы",
            .en: "Total"
        ],
        "proceed_to_checkout": [
            .ru: "Оформить заказ",
            .kk: "Тапсырысты ресімдеу",
            .en: "Proceed to checkout"
        ],
        "cart_empty_title": [
            .ru: "Ваша корзина пуста",
            .kk: "Себетіңіз бос",
            .en: "Your cart is empty"
        ],
        "cart_empty_subtitle": [
            .ru: "Похоже, вы ещё не добавили блюда.",
            .kk: "Сіз әлі ешқандай тағам қоспаған сияқтысыз.",
            .en: "Looks like you haven't added any items yet."
        ],
        "restore_demo_items": [
            .ru: "Восстановить демо-товары",
            .kk: "Демо тауарларды қайтару",
            .en: "Restore Demo Cart Items"
        ],
        
        // Checkout Screen
        "checkout": [
            .ru: "Оформление заказа",
            .kk: "Тапсырысты ресімдеу",
            .en: "Checkout"
        ],
        "step_delivery": [
            .ru: "Доставка",
            .kk: "Жеткізу",
            .en: "Delivery"
        ],
        "step_payment": [
            .ru: "Оплата",
            .kk: "Төлем",
            .en: "Payment"
        ],
        "step_review": [
            .ru: "Проверка",
            .kk: "Тексеру",
            .en: "Review"
        ],
        "delivery_address": [
            .ru: "Адрес доставки",
            .kk: "Жеткізу мекенжайы",
            .en: "Delivery address"
        ],
        "change": [
            .ru: "Изменить",
            .kk: "Өзгерту",
            .en: "Change"
        ],
        "time": [
            .ru: "Время",
            .kk: "Уақыты",
            .en: "Time"
        ],
        "payment_method": [
            .ru: "Способ оплаты",
            .kk: "Төлем әдісі",
            .en: "Payment Method"
        ],
        "cash_on_delivery": [
            .ru: "Наличными при получении",
            .kk: "Қолма-қол ақшамен",
            .en: "Cash on delivery"
        ],
        "pay_online": [
            .ru: "Оплата картой онлайн",
            .kk: "Картамен онлайн төлеу",
            .en: "Pay online"
        ],
        "place_order": [
            .ru: "Подтвердить заказ",
            .kk: "Тапсырысты растау",
            .en: "Place Order"
        ],
        "placing_order": [
            .ru: "Оформление заказа...",
            .kk: "Тапсырыс ресімделуде...",
            .en: "Placing Order..."
        ],
        
        // Order Confirmation
        "order_success_title": [
            .ru: "Заказ успешно оформлен!",
            .kk: "Тапсырыс сәтті ресімделді!",
            .en: "Order Placed Successfully!"
        ],
        "order_id": [
            .ru: "Номер заказа",
            .kk: "Тапсырыс нөмірі",
            .en: "Order ID"
        ],
        "estimated_arrival": [
            .ru: "Ожидаемое прибытие",
            .kk: "Күтілетін уақыт",
            .en: "Estimated Arrival"
        ],
        "amount_paid": [
            .ru: "К оплате",
            .kk: "Төленетін сома",
            .en: "Amount Paid"
        ],
        "back_to_home": [
            .ru: "На главную",
            .kk: "Басты бетке",
            .en: "Back to Home"
        ],
        
        // Profile & Settings
        "app_language": [
            .ru: "Язык приложения",
            .kk: "Қолданба тілі",
            .en: "App Language"
        ],
        "select_language": [
            .ru: "Выберите язык",
            .kk: "Тілді таңдаңыз",
            .en: "Select Language"
        ],
        "saved_addresses": [
            .ru: "Мои адреса",
            .kk: "Менің мекенжайларым",
            .en: "Saved Addresses"
        ],
        "payment_methods": [
            .ru: "Способы оплаты",
            .kk: "Төлем әдістері",
            .en: "Payment Methods"
        ],
        "order_history": [
            .ru: "История заказов",
            .kk: "Тапсырыстар тарихы",
            .en: "Order History"
        ],
        "notifications": [
            .ru: "Уведомления",
            .kk: "Хабарландырулар",
            .en: "Notifications"
        ],
        "help_support": [
            .ru: "Помощь и поддержка",
            .kk: "Көмек және қолдау",
            .en: "Help & Support"
        ],
        "backend_connected": [
            .ru: "Бэкенд подключен (Spring Boot)",
            .kk: "Бэкенд қосылған (Spring Boot)",
            .en: "Backend Connected (Spring Boot)"
        ],
        "backend_offline": [
            .ru: "Режим: Автономный / Локальный",
            .kk: "Режим: Автономды / Жергілікті",
            .en: "Backend Mode: Local / Standalone"
        ],
        "no_favorites": [
            .ru: "Пока нет избранного",
            .kk: "Әзірге таңдаулылар жоқ",
            .en: "No Favorites Yet"
        ],
        "no_favorites_sub": [
            .ru: "Нажмите на сердечко у ресторана, чтобы сохранить его здесь.",
            .kk: "Мейрамхананы сақтау үшін жүрекше белгішесін басыңыз.",
            .en: "Tap the heart icon on any restaurant to save it here."
        ]
    ]
}

// Global helper for concise localized strings
func tr(_ key: String) -> String {
    LocalizationManager.shared.tr(key)
}
