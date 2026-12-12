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
        "venue_courier_note": [
            .ru: "Привезёт курьер заведения, доставка бесплатная",
            .kk: "Мекеменің курьері әкеледі, жеткізу тегін",
            .en: "Delivered by the venue's own courier, free of charge"
        ],
        "venue_courier_short": [
            .ru: "Курьер заведения",
            .kk: "Мекеме курьері",
            .en: "Venue's courier"
        ],
        "delivered_by": [
            .ru: "Доставит",
            .kk: "Жеткізеді",
            .en: "Delivered by"
        ],
        "pickup_only": [
            .ru: "Только самовывоз",
            .kk: "Тек өзі алып кету",
            .en: "Pickup only"
        ],
        "pickup_only_hint": [
            .ru: "У заведения пока нет своих курьеров: заказ можно забрать самому",
            .kk: "Мекеменің әзірге өз курьерлері жоқ: тапсырысты өзіңіз алып кете аласыз",
            .en: "This venue has no couriers of its own yet: pick your order up yourself"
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
        ],
        "order_type_delivery": [
            .ru: "Доставка",
            .kk: "Жеткізу",
            .en: "Delivery"
        ],
        "order_type_pickup": [
            .ru: "Самовывоз",
            .kk: "Өзім алып кетемін",
            .en: "Pickup"
        ],
        "pickup_header": [
            .ru: "Самовывоз из ресторана",
            .kk: "Мейрамханадан алып кету",
            .en: "Pickup from restaurant"
        ],
        "pickup_point": [
            .ru: "Где забрать",
            .kk: "Қайдан алу керек",
            .en: "Pickup point"
        ],
        "ready_in": [
            .ru: "Будет готов через",
            .kk: "Дайын болады",
            .en: "Ready in"
        ],
        "pickup_hint": [
            .ru: "Заказ будет ждать вас у кассы — назовите номер заказа",
            .kk: "Тапсырыс кассада күтеді — тапсырыс нөмірін айтыңыз",
            .en: "Your order will wait at the counter — just tell them your order number"
        ],
        "step_receive": [
            .ru: "Получение",
            .kk: "Алу",
            .en: "Receive"
        ],
        "delivery_cost_line": [
            .ru: "Доставка",
            .kk: "Жеткізу",
            .en: "Delivery"
        ],
        "out_of_zone_short": [
            .ru: "Вне зоны",
            .kk: "Аймақтан тыс",
            .en: "Out of zone"
        ],
        "address_not_found_short": [
            .ru: "Адрес не найден",
            .kk: "Мекенжай табылмады",
            .en: "Address not found"
        ],
        "out_of_zone_hint": [
            .ru: "Этот ресторан не доставляет на выбранный адрес. Выберите другой адрес или самовывоз.",
            .kk: "Бұл мейрамхана таңдалған мекенжайға жеткізбейді. Басқа мекенжайды немесе алып кетуді таңдаңыз.",
            .en: "This restaurant doesn't deliver to the selected address. Choose another address or pickup."
        ],
        "address_not_found_hint": [
            .ru: "Не удалось найти адрес на карте. Проверьте город, улицу и номер дома.",
            .kk: "Мекенжай картадан табылмады. Қаланы, көшені және үй нөмірін тексеріңіз.",
            .en: "Couldn't find this address on the map. Check the city, street and building number."
        ],
        "calculating_fee": [
            .ru: "Рассчитываем стоимость…",
            .kk: "Құнын есептеп жатырмыз…",
            .en: "Calculating price…"
        ],
        "small_order_fee": [
            .ru: "Доплата за маленький заказ",
            .kk: "Шағын тапсырыс үшін қосымша ақы",
            .en: "Small order fee"
        ],
        "small_order_hint": [
            .ru: "Не будет при заказе от {amount}",
            .kk: "{amount} бастап тапсырыс берсеңіз, болмайды",
            .en: "Not charged on orders from {amount}"
        ],
        "surge_hint": [
            .ru: "Сейчас повышенный спрос — доставка дороже обычного",
            .kk: "Қазір сұраныс жоғары — жеткізу әдеттегіден қымбат",
            .en: "High demand right now — delivery costs more than usual"
        ],
        "next_step_hint": [
            .ru: "Добавьте ещё {amount} — доставка {fee}",
            .kk: "Тағы {amount} қосыңыз — жеткізу {fee}",
            .en: "Add {amount} more — delivery {fee}"
        ],
        "delivery_tariff_hint": [
            .ru: "Как в такси: 400 ₸ за первые 2 км, далее 100 ₸ за км",
            .kk: "Таксидегідей: алғашқы 2 км үшін 400 ₸, әрі қарай км үшін 100 ₸",
            .en: "Like a taxi: 400 ₸ for the first 2 km, then 100 ₸ per km"
        ],
        "choose_on_map": [
            .ru: "Выбрать на карте",
            .kk: "Картадан таңдау",
            .en: "Choose on map"
        ],
        "choose_on_map_sub": [
            .ru: "Укажите точку, куда привезти заказ",
            .kk: "Тапсырысты қайда жеткізу керектігін көрсетіңіз",
            .en: "Show where to bring your order"
        ],
        "point_on_map_selected": [
            .ru: "Точка на карте выбрана",
            .kk: "Картадағы нүкте таңдалды",
            .en: "Point on the map selected"
        ],
        "map_title": [
            .ru: "Адрес на карте",
            .kk: "Картадағы мекенжай",
            .en: "Address on map"
        ],
        "locating_address": [
            .ru: "Определяем адрес…",
            .kk: "Мекенжайды анықтап жатырмыз…",
            .en: "Finding address…"
        ],
        "move_map_hint": [
            .ru: "Двигайте карту, чтобы поставить метку на ваш дом",
            .kk: "Белгіні үйіңізге қою үшін картаны жылжытыңыз",
            .en: "Move the map to place the pin on your building"
        ],
        "confirm_address": [
            .ru: "Подтвердить адрес",
            .kk: "Мекенжайды растау",
            .en: "Confirm address"
        ],
        "location_denied": [
            .ru: "Нет доступа к геолокации — разрешите его в Настройках",
            .kk: "Геолокацияға рұқсат жоқ — Баптауларда рұқсат беріңіз",
            .en: "No location access — allow it in Settings"
        ],
        "location_unavailable": [
            .ru: "Не удалось определить местоположение — передвиньте карту или найдите адрес",
            .kk: "Орналасқан жерді анықтау мүмкін болмады — картаны жылжытыңыз немесе мекенжайды іздеңіз",
            .en: "Couldn't determine your location — move the map or search for the address"
        ],
        "edit_profile": [.ru: "Мои данные", .kk: "Менің деректерім", .en: "My details"],
        "profile_name": [.ru: "Имя", .kk: "Аты", .en: "Name"],
        "profile_name_placeholder": [.ru: "Как к вам обращаться", .kk: "Сізге қалай жүгінеміз", .en: "Your name"],
        "profile_phone": [.ru: "Телефон", .kk: "Телефон", .en: "Phone"],
        "profile_email": [.ru: "Email", .kk: "Email", .en: "Email"],
        "profile_fill_in": [.ru: "Ваше имя", .kk: "Сіздің атыңыз", .en: "Your name"],
        "profile_tap_to_edit": [.ru: "Добавьте имя и телефон", .kk: "Аты мен телефонды қосыңыз", .en: "Add name and phone"],
        "profile_invalid_phone": [.ru: "Введите номер полностью", .kk: "Нөмірді толық енгізіңіз", .en: "Enter the full number"],
        "profile_invalid_email": [.ru: "Неверный email", .kk: "Email қате", .en: "Invalid email"],
        "payment_cards_hint": [.ru: "Оплата заказов только банковской картой онлайн. Выбранная карта будет использоваться по умолчанию", .kk: "Тапсырыстар тек банк картасымен онлайн төленеді. Таңдалған карта әдепкі бойынша қолданылады", .en: "Orders are paid online by bank card only. The selected card is used by default"],
        "map_search_placeholder": [.ru: "Поиск адреса или места", .kk: "Мекенжай немесе орын іздеу", .en: "Search address or place"],
        "recommended_for_you": [.ru: "Рекомендации для вас", .kk: "Сізге ұсынамыз", .en: "Recommended for you"],
        "also_ordered": [.ru: "С этим также заказывают", .kk: "Мұнымен бірге тапсырыс береді", .en: "Often ordered together"],
        "add_n_for": [.ru: "Добавить %d за %@", .kk: "%d қосу · %@", .en: "Add %d for %@"],
        "reviews_link": [.ru: "Отзывы", .kk: "Пікірлер", .en: "Reviews"],
        "delivery_time_label": [.ru: "Доставка", .kk: "Жеткізу", .en: "Delivery"],
        "cart_browse_venues": [.ru: "Выбрать заведение", .kk: "Мекеме таңдау", .en: "Browse venues"],
        "catalog_error": [.ru: "Не удалось загрузить заведения — проверьте интернет", .kk: "Мекемелерді жүктеу мүмкін болмады — интернетті тексеріңіз", .en: "Couldn't load venues — check your connection"],
        "retry_btn": [.ru: "Повторить", .kk: "Қайталау", .en: "Try again"],
        "delivery_free": [.ru: "Бесплатно", .kk: "Тегін", .en: "Free"],
        "new_badge": [.ru: "Новое", .kk: "Жаңа", .en: "New"],
        "closed_badge": [.ru: "Закрыто", .kk: "Жабық", .en: "Closed"],
        "search_menu_placeholder": [.ru: "Поиск по меню", .kk: "Мәзір бойынша іздеу", .en: "Search the menu"],
        "nothing_found_menu": [.ru: "Ничего не найдено", .kk: "Ештеңе табылмады", .en: "Nothing found"],
        "quick_personalization": [.ru: "Быстрая персонализация", .kk: "Жылдам баптау", .en: "Quick personalization"],
        "quick_personalization_sub": [.ru: "Вы сможете изменить выбор перед размещением заказа", .kk: "Тапсырыс бермес бұрын таңдауды өзгерте аласыз", .en: "You can change your choice before placing the order"],
        "ordered_by_users": [.ru: "Заказывали: %d+ пользователей", .kk: "Тапсырыс бергендер: %d+", .en: "Ordered by %d+ users"],
        "option_required": [.ru: "Обязательно", .kk: "Міндетті", .en: "Required"],
        "options_pick_one": [.ru: "Выберите 1 опцию", .kk: "1 нұсқаны таңдаңыз", .en: "Choose 1 option"],
        "options_pick_up_to": [.ru: "Можно выбрать до %d", .kk: "%d дейін таңдауға болады", .en: "Choose up to %d"],
        "options_remove_hint": [.ru: "Отметьте, что убрать из блюда", .kk: "Тағамнан не алып тастау керек екенін белгілеңіз", .en: "Mark what to leave out"],
        "option_without": [.ru: "Без", .kk: "Алып тастау:", .en: "No"],
        "choose_option_group": [.ru: "Выберите: %@", .kk: "Таңдаңыз: %@", .en: "Choose: %@"],
        "add_card": [.ru: "Добавить карту", .kk: "Карта қосу", .en: "Add card"],
        "delete_card": [.ru: "Удалить карту", .kk: "Картаны жою", .en: "Delete card"],
        "card_generic": [.ru: "Карта", .kk: "Карта", .en: "Card"],
        "card_expires": [.ru: "Действует до", .kk: "Жарамдылық мерзімі", .en: "Expires"],
        "card_number": [.ru: "Номер карты", .kk: "Карта нөмірі", .en: "Card number"],
        "card_expiry_placeholder": [.ru: "ММ/ГГ", .kk: "АА/ЖЖ", .en: "MM/YY"],
        "card_holder": [.ru: "Имя владельца (необязательно)", .kk: "Иесінің аты (міндетті емес)", .en: "Cardholder name (optional)"],
        "card_invalid_number": [.ru: "Неверный номер карты", .kk: "Карта нөмірі қате", .en: "Invalid card number"],
        "card_invalid_expiry": [.ru: "Неверный или истёкший срок действия", .kk: "Мерзімі қате немесе өтіп кеткен", .en: "Invalid or expired date"],
        "card_security_note": [.ru: "Мы не храним полный номер карты и CVV — только последние 4 цифры", .kk: "Біз картаның толық нөмірі мен CVV-ді сақтамаймыз — тек соңғы 4 цифрын", .en: "We never store the full card number or CVV — only the last 4 digits"],
        "add_card_to_order": [.ru: "Добавьте карту, чтобы оформить заказ", .kk: "Тапсырыс беру үшін карта қосыңыз", .en: "Add a card to place the order"],
        "no_orders_yet": [.ru: "Заказов пока нет", .kk: "Әзірге тапсырыс жоқ", .en: "No orders yet"],
        "no_orders_hint": [.ru: "Здесь появятся ваши заказы после оформления", .kk: "Тапсырыстарыңыз рәсімделгеннен кейін осында шығады", .en: "Your orders will appear here"],
        "order_details": [.ru: "Детали заказа", .kk: "Тапсырыс мәліметтері", .en: "Order details"],
        "status_delivered": [.ru: "Доставлен", .kk: "Жеткізілді", .en: "Delivered"],
        "status_picked_up": [.ru: "Получен", .kk: "Алынды", .en: "Picked up"],
        "status_preparing": [.ru: "Готовится", .kk: "Дайындалуда", .en: "Preparing"],
        "status_on_the_way": [.ru: "В пути", .kk: "Жолда", .en: "On the way"],
        "notif_order_status": [.ru: "Статус заказа", .kk: "Тапсырыс күйі", .en: "Order status"],
        "notif_order_status_sub": [.ru: "Принят, готовится, курьер заведения в пути", .kk: "Қабылданды, дайындалуда, мекеме курьері жолда", .en: "Accepted, preparing, the venue's courier is on the way"],
        "notif_promos": [.ru: "Акции и скидки", .kk: "Акциялар мен жеңілдіктер", .en: "Promotions"],
        "notif_promos_sub": [.ru: "Промокоды и спецпредложения", .kk: "Промокодтар мен арнайы ұсыныстар", .en: "Promo codes and special offers"],
        "notif_sound": [.ru: "Звук", .kk: "Дыбыс", .en: "Sound"],
        "notif_denied": [.ru: "Уведомления выключены в настройках iPhone", .kk: "Хабарландырулар iPhone баптауларында өшірілген", .en: "Notifications are off in iPhone Settings"],
        "open_settings": [.ru: "Открыть", .kk: "Ашу", .en: "Open"],
        "support_call": [.ru: "Позвонить", .kk: "Қоңырау шалу", .en: "Call us"],
        "support_whatsapp_sub": [.ru: "Ответим в течение 5 минут", .kk: "5 минут ішінде жауап береміз", .en: "We reply within 5 minutes"],
        "support_email": [.ru: "Написать на почту", .kk: "Поштаға жазу", .en: "Email us"],
        "faq_title": [.ru: "Частые вопросы", .kk: "Жиі қойылатын сұрақтар", .en: "FAQ"],
        "faq_delivery_cost_q": [.ru: "Сколько стоит доставка?", .kk: "Жеткізу қанша тұрады?", .en: "How much is delivery?"],
        "faq_delivery_cost_a": [.ru: "Доставка бесплатная. Заказ привозит курьер самого заведения, а не Lowlight. Если у заведения нет своих курьеров, доступен только самовывоз.", .kk: "Жеткізу тегін. Тапсырысты Lowlight емес, мекеменің өз курьері әкеледі. Мекеменің өз курьерлері болмаса, тек өзі алып кету қолжетімді.", .en: "Delivery is free. Your order is brought by the venue's own courier, not by Lowlight. If a venue has no couriers of its own, only pickup is available."],
        "faq_delivery_time_q": [.ru: "Сколько ждать заказ?", .kk: "Тапсырысты қанша күту керек?", .en: "How long does delivery take?"],
        "faq_delivery_time_a": [.ru: "Примерное время указано на карточке ресторана. Обычно 30–50 минут.", .kk: "Шамамен уақыт мейрамхана карточкасында көрсетілген. Әдетте 30–50 минут.", .en: "The estimate is shown on the restaurant card, usually 30–50 minutes."],
        "faq_pickup_q": [.ru: "Как работает самовывоз?", .kk: "Өзі алып кету қалай жұмыс істейді?", .en: "How does pickup work?"],
        "faq_pickup_a": [.ru: "Выберите «Самовывоз», оформите заказ и заберите его в ресторане к указанному времени.", .kk: "«Өзі алып кету» таңдап, тапсырысты рәсімдеп, көрсетілген уақытта мейрамханадан алыңыз.", .en: "Choose Pickup, place the order and collect it at the restaurant at the shown time."],
        "faq_payment_q": [.ru: "Какие способы оплаты есть?", .kk: "Қандай төлем тәсілдері бар?", .en: "Which payment methods are available?"],
        "faq_payment_a": [.ru: "Только банковской картой онлайн — добавьте карту в Профиль → Способы оплаты.", .kk: "Тек банк картасымен онлайн — картаны Профиль → Төлем тәсілдері бөлімінде қосыңыз.", .en: "Online by bank card only — add a card in Profile → Payment methods."],
        "faq_cancel_q": [.ru: "Можно ли отменить заказ?", .kk: "Тапсырыстан бас тартуға бола ма?", .en: "Can I cancel an order?"],
        "faq_cancel_a": [.ru: "Да, пока ресторан не начал готовить. Свяжитесь с поддержкой как можно скорее.", .kk: "Иә, мейрамхана дайындауды бастағанға дейін. Қолдау қызметіне тезірек хабарласыңыз.", .en: "Yes, until the restaurant starts cooking. Contact support as soon as possible."],
        "faq_wrong_order_q": [.ru: "Привезли не то или чего-то не хватает", .kk: "Басқа тапсырыс әкелді немесе бірдеңе жетіспейді", .en: "Wrong or missing items"],
        "faq_wrong_order_a": [.ru: "Напишите нам в WhatsApp с номером заказа и фото — вернём деньги или привезём недостающее.", .kk: "Тапсырыс нөмірі мен фотосын WhatsApp-қа жіберіңіз — ақшаны қайтарамыз немесе жетіспейтінін әкелеміз.", .en: "Message us on WhatsApp with the order number and a photo — we'll refund or bring what's missing."],
        "add_address": [
            .ru: "Добавить адрес",
            .kk: "Мекенжай қосу",
            .en: "Add Address"
        ],
        "edit_address": [
            .ru: "Изменить адрес",
            .kk: "Мекенжайды өзгерту",
            .en: "Edit Address"
        ],
        "new_address": [
            .ru: "Новый адрес",
            .kk: "Жаңа мекенжай",
            .en: "New Address"
        ],
        "address_name": [
            .ru: "Название",
            .kk: "Атауы",
            .en: "Name"
        ],
        "address_name_placeholder": [
            .ru: "Например: Дом",
            .kk: "Мысалы: Үй",
            .en: "e.g. Home"
        ],
        "address_field": [
            .ru: "Адрес",
            .kk: "Мекенжай",
            .en: "Address"
        ],
        "address_field_placeholder": [
            .ru: "Город, улица, дом, квартира",
            .kk: "Қала, көше, үй, пәтер",
            .en: "City, street, building, apt"
        ],
        "save": [
            .ru: "Сохранить",
            .kk: "Сақтау",
            .en: "Save"
        ],
        "cancel": [
            .ru: "Отмена",
            .kk: "Болдырмау",
            .en: "Cancel"
        ],
        "delete_address": [
            .ru: "Удалить адрес",
            .kk: "Мекенжайды жою",
            .en: "Delete Address"
        ],
        "auth_welcome": [
            .ru: "Добро пожаловать",
            .kk: "Қош келдіңіз",
            .en: "Welcome"
        ],
        "auth_register_title": [
            .ru: "Создайте аккаунт",
            .kk: "Аккаунт жасаңыз",
            .en: "Create an account"
        ],
        "auth_subtitle": [
            .ru: "Войдите или зарегистрируйтесь, чтобы заказать доставку",
            .kk: "Жеткізуге тапсырыс беру үшін кіріңіз немесе тіркеліңіз",
            .en: "Sign in or sign up to order delivery"
        ],
        "auth_tab_phone": [
            .ru: "Телефон",
            .kk: "Телефон",
            .en: "Phone"
        ],
        "auth_tab_email": [
            .ru: "Почта",
            .kk: "Пошта",
            .en: "Email"
        ],
        "auth_name": [
            .ru: "Имя",
            .kk: "Аты",
            .en: "Name"
        ],
        "auth_email": [
            .ru: "Электронная почта",
            .kk: "Электрондық пошта",
            .en: "Email"
        ],
        "auth_phone": [
            .ru: "Номер телефона",
            .kk: "Телефон нөмірі",
            .en: "Phone number"
        ],
        "auth_password": [
            .ru: "Пароль",
            .kk: "Құпиясөз",
            .en: "Password"
        ],
        "auth_password_hint": [
            .ru: "От 8 до 64 символов, латинские буквы и цифры",
            .kk: "8–64 таңба, латын әріптері мен сандар",
            .en: "8 to 64 characters, Latin letters and digits"
        ],
        "auth_login_btn": [
            .ru: "Войти",
            .kk: "Кіру",
            .en: "Sign in"
        ],
        "auth_register_btn": [
            .ru: "Зарегистрироваться",
            .kk: "Тіркелу",
            .en: "Sign up"
        ],
        "auth_no_account": [
            .ru: "Нет аккаунта?",
            .kk: "Аккаунтыңыз жоқ па?",
            .en: "No account?"
        ],
        "auth_have_account": [
            .ru: "Уже есть аккаунт?",
            .kk: "Аккаунтыңыз бар ма?",
            .en: "Already have an account?"
        ],
        "auth_sign_up_link": [
            .ru: "Регистрация",
            .kk: "Тіркелу",
            .en: "Sign up"
        ],
        "auth_sign_in_link": [
            .ru: "Войти",
            .kk: "Кіру",
            .en: "Sign in"
        ],
        "auth_or_via": [
            .ru: "или войдите через",
            .kk: "немесе арқылы кіріңіз",
            .en: "or continue with"
        ],
        "auth_terms": [
            .ru: "Продолжая, вы принимаете {terms:Пользовательское соглашение} и {privacy:Политику конфиденциальности}",
            .kk: "Жалғастыра отырып, сіз {terms:Пайдаланушы келісімін} және {privacy:Құпиялылық саясатын} қабылдайсыз",
            .en: "By continuing you accept the {terms:Terms of Service} and {privacy:Privacy Policy}"
        ],
        "auth_err_name": [
            .ru: "Введите имя",
            .kk: "Атыңызды енгізіңіз",
            .en: "Enter your name"
        ],
        "auth_err_email": [
            .ru: "Неверный адрес почты",
            .kk: "Пошта мекенжайы қате",
            .en: "Invalid email address"
        ],
        "auth_err_phone": [
            .ru: "Введите номер полностью: 10 цифр после +7",
            .kk: "Нөмірді толық енгізіңіз: +7-ден кейін 10 сан",
            .en: "Enter the full number: 10 digits after +7"
        ],
        "auth_err_password": [
            .ru: "Пароль должен быть от 8 до 64 символов",
            .kk: "Құпиясөз 8–64 таңбадан тұруы керек",
            .en: "Password must be 8 to 64 characters"
        ],
        "auth_err_wrong": [
            .ru: "Неверный логин или пароль",
            .kk: "Логин немесе құпиясөз қате",
            .en: "Wrong login or password"
        ],
        "auth_err_wrong_data": [
            .ru: "Проверьте введённые данные",
            .kk: "Енгізілген деректерді тексеріңіз",
            .en: "Check the entered data"
        ],
        "auth_err_exists": [
            .ru: "Аккаунт с такими данными уже существует",
            .kk: "Мұндай аккаунт бар",
            .en: "An account with these details already exists"
        ],
        "auth_err_server": [
            .ru: "Сервер недоступен, попробуйте позже",
            .kk: "Сервер қолжетімсіз, кейінірек көріңіз",
            .en: "Server error, try again later"
        ],
        "auth_google_failed": [
            .ru: "Не удалось войти через Google",
            .kk: "Google арқылы кіру мүмкін болмады",
            .en: "Google sign-in failed"
        ],
        "auth_google_not_configured": [
            .ru: "Вход через Google ещё не настроен: нужен OAuth Client ID",
            .kk: "Google арқылы кіру әлі бапталмаған",
            .en: "Google sign-in is not configured yet (OAuth client ID missing)"
        ],
        "auth_apple_failed": [
            .ru: "Не удалось войти через Apple ID",
            .kk: "Apple ID арқылы кіру мүмкін болмады",
            .en: "Sign in with Apple failed"
        ],
        "logout": [
            .ru: "Выйти из аккаунта",
            .kk: "Аккаунттан шығу",
            .en: "Sign out"
        ],
        "logout_confirm": [
            .ru: "Выйти из аккаунта?",
            .kk: "Аккаунттан шығасыз ба?",
            .en: "Sign out?"
        ],
        "auth_password_confirm": [
            .ru: "Повторите пароль",
            .kk: "Құпиясөзді қайталаңыз",
            .en: "Repeat password"
        ],
        "auth_err_password_mismatch": [
            .ru: "Пароли не совпадают",
            .kk: "Құпиясөздер сәйкес келмейді",
            .en: "Passwords don't match"
        ],
        "auth_err_enter_password": [
            .ru: "Введите пароль",
            .kk: "Құпиясөзді енгізіңіз",
            .en: "Enter your password"
        ],
        "delete_account_failed": [
            .ru: "Не удалось удалить аккаунт — проверьте интернет и попробуйте ещё раз",
            .kk: "Аккаунтты жою мүмкін болмады — интернетті тексеріп, қайталап көріңіз",
            .en: "Couldn't delete the account — check your connection and try again"
        ],
        "delete_account_text": [
            .ru: "Мы удалим ваши личные данные: имя, телефон, почту и сохранённые карты. История заказов останется без привязки к вам. Отменить это нельзя.",
            .kk: "Жеке деректеріңізді жоямыз: аты, телефон, пошта және сақталған карталар. Тапсырыстар тарихы сізге байланыссыз қалады. Мұны қайтару мүмкін емес.",
            .en: "We'll delete your personal data: name, phone, email and saved cards. Order history stays, no longer linked to you. This can't be undone."
        ],
        "delete_account_confirm": [
            .ru: "Удалить аккаунт?",
            .kk: "Аккаунтты жоясыз ба?",
            .en: "Delete your account?"
        ],
        "delete_account_action": [
            .ru: "Удалить",
            .kk: "Жою",
            .en: "Delete"
        ],
        "delete_account": [
            .ru: "Удалить аккаунт",
            .kk: "Аккаунтты жою",
            .en: "Delete account"
        ],
        "legal_consent": [
            .ru: "Согласие на обработку данных",
            .kk: "Деректерді өңдеуге келісім",
            .en: "Personal data consent"
        ],
        "legal_privacy": [
            .ru: "Политика конфиденциальности",
            .kk: "Құпиялылық саясаты",
            .en: "Privacy Policy"
        ],
        "legal_terms": [
            .ru: "Пользовательское соглашение",
            .kk: "Пайдаланушы келісімі",
            .en: "Terms of Service"
        ],
        "auth_err_consent": [
            .ru: "Чтобы зарегистрироваться, примите соглашение и дайте согласие на обработку данных",
            .kk: "Тіркелу үшін келісімді қабылдап, деректерді өңдеуге келісім беріңіз",
            .en: "To sign up, accept the terms and consent to data processing"
        ],
        "auth_consent_checkbox": [
            .ru: "Я принимаю {terms:Пользовательское соглашение} и даю {consent:согласие на обработку персональных данных} согласно {privacy:Политике конфиденциальности}",
            .kk: "Мен {terms:Пайдаланушы келісімін} қабылдаймын және {privacy:Құпиялылық саясатына} сәйкес {consent:дербес деректерді өңдеуге келісім} беремін",
            .en: "I accept the {terms:Terms of Service} and give {consent:consent to the processing of my personal data} under the {privacy:Privacy Policy}"
        ],
        "auth_err_password_weak": [
            .ru: "Добавьте хотя бы одну букву и одну цифру",
            .kk: "Кемінде бір әріп пен бір сан қосыңыз",
            .en: "Add at least one letter and one digit"
        ],
        "auth_err_password_long": [
            .ru: "Пароль не может быть длиннее 64 символов",
            .kk: "Құпиясөз 64 таңбадан аспауы керек",
            .en: "Password can't be longer than 64 characters"
        ],
        "auth_err_password_chars": [
            .ru: "Пароль может содержать только латинские буквы, цифры и символы",
            .kk: "Құпиясөзде тек латын әріптері, сандар мен таңбалар болуы мүмкін",
            .en: "Password can only contain Latin letters, digits and symbols"
        ],
        "bonus_title": [
            .ru: "Бонусы заведения",
            .kk: "Мекеме бонустары",
            .en: "Venue bonuses"
        ],
        "bonus_badge": [
            .ru: "Бонусы %@",
            .kk: "Бонустар %@",
            .en: "Bonuses %@"
        ],
        "bonus_yours": [
            .ru: "у вас",
            .kk: "сізде",
            .en: "you have"
        ],
        "bonus_balance": [
            .ru: "Баланс",
            .kk: "Баланс",
            .en: "Balance"
        ],
        "bonus_can_spend": [
            .ru: "Можно оплатить бонусами до %@",
            .kk: "Бонуспен %@ дейін төлеуге болады",
            .en: "Pay up to %@ with bonuses"
        ],
        "bonus_none_yet": [
            .ru: "Бонусов здесь пока нет — они начислятся после первого заказа",
            .kk: "Мұнда әзірге бонус жоқ — алғашқы тапсырыстан кейін есептеледі",
            .en: "No bonuses here yet — they'll be credited after your first order"
        ],
        "bonus_will_earn": [
            .ru: "Начислим +%@ бонусов после получения заказа",
            .kk: "Тапсырысты алғаннан кейін +%@ бонус есептейміз",
            .en: "You'll earn +%@ in bonuses once you get the order"
        ],
        "bonus_paid_with": [
            .ru: "Оплачено бонусами",
            .kk: "Бонуспен төленді",
            .en: "Paid with bonuses"
        ],
        "bonus_after_delivery": [
            .ru: "Бонусы после получения",
            .kk: "Алғаннан кейінгі бонустар",
            .en: "Bonuses after receipt"
        ],
        "bonus_rules": [
            .ru: "Начисляем %@ от суммы заказа. Бонусами можно оплатить до %@ заказа. Сгорают через %ld дней без заказов здесь.",
            .kk: "Тапсырыс сомасының %@ есептейміз. Бонуспен тапсырыстың %@ дейін төлеуге болады. Мұнда %ld күн тапсырыс болмаса, күйіп кетеді.",
            .en: "We credit %@ of the order total. Bonuses can cover up to %@ of an order. They expire after %ld days without orders here."
        ],
        "my_bonuses": [
            .ru: "Мои бонусы",
            .kk: "Менің бонустарым",
            .en: "My bonuses"
        ],
        "bonus_explainer": [
            .ru: "У каждого заведения своя бонусная программа. Бонусы, накопленные в заведении, можно потратить только в нём же. 1 бонус = 1 ₸.",
            .kk: "Әр мекеменің өз бонустық бағдарламасы бар. Мекемеде жиналған бонустарды тек сол жерде жұмсауға болады. 1 бонус = 1 ₸.",
            .en: "Every venue runs its own bonus program. Bonuses earned at a venue can be spent only there. 1 bonus = 1 ₸."
        ],
        "bonus_empty": [
            .ru: "Бонусов пока нет",
            .kk: "Әзірге бонус жоқ",
            .en: "No bonuses yet"
        ],
        "bonus_empty_hint": [
            .ru: "Заказывайте в заведениях с отметкой 🎁 — бонусы начислятся после получения заказа",
            .kk: "🎁 белгісі бар мекемелерден тапсырыс беріңіз — бонустар тапсырысты алғаннан кейін есептеледі",
            .en: "Order from venues marked 🎁 — bonuses are credited once you get the order"
        ],
        "bonus_pending": [
            .ru: "+%@ начислится после получения заказа",
            .kk: "+%@ тапсырысты алғаннан кейін есептеледі",
            .en: "+%@ will be credited once you get the order"
        ],
        "bonus_paused": [
            .ru: "Заведение приостановило начисление, но накопленные бонусы можно потратить",
            .kk: "Мекеме есептеуді тоқтатты, бірақ жиналған бонустарды жұмсауға болады",
            .en: "The venue paused new bonuses, but you can still spend what you have"
        ],
        "bonus_expires": [
            .ru: "Сгорят %@, если не будет заказов",
            .kk: "Тапсырыс болмаса, %@ күйеді",
            .en: "Expire on %@ without new orders"
        ],
        "bonus_card_title": [
            .ru: "%@ бонусами с каждого заказа",
            .kk: "Әр тапсырыстан %@ бонус",
            .en: "%@ back in bonuses on every order"
        ],
        "bonus_card_balance_title": [
            .ru: "У вас %@ бонусов",
            .kk: "Сізде %@ бонус",
            .en: "You have %@ in bonuses"
        ],
        "bonus_card_sub": [
            .ru: "Оплачивайте ими до %@ заказа · подробнее",
            .kk: "Тапсырыстың %@ дейін төлеңіз · толығырақ",
            .en: "Pay up to %@ of an order with them · details"
        ],
        "bonus_card_sub_balance": [
            .ru: "У вас %@ · оплата бонусами до %@ заказа",
            .kk: "Сізде %@ · бонуспен тапсырыстың %@ дейін",
            .en: "You have %@ · pay up to %@ of an order"
        ],
        "bonus_sheet_title": [
            .ru: "Бонусная программа",
            .kk: "Бонустық бағдарлама",
            .en: "Bonus program"
        ],
        "bonus_step_earn": [
            .ru: "Заказывайте — %@ от суммы вернётся бонусами после получения заказа",
            .kk: "Тапсырыс беріңіз — сомасының %@ тапсырысты алғаннан кейін бонус болып қайтады",
            .en: "Order — %@ of the total comes back as bonuses once you get the order"
        ],
        "bonus_step_spend": [
            .ru: "Оплачивайте бонусами до %@ следующих заказов",
            .kk: "Келесі тапсырыстардың %@ дейін бонуспен төлеңіз",
            .en: "Pay up to %@ of your next orders with bonuses"
        ],
        "bonus_step_expire": [
            .ru: "Бонусы действуют %ld дней после последнего заказа и тратятся только в этом заведении",
            .kk: "Бонустар соңғы тапсырыстан кейін %ld күн жарамды және тек осы мекемеде жұмсалады",
            .en: "Bonuses last %ld days after your last order and can be spent only at this venue"
        ],
        "bonus_rate": [
            .ru: "1 бонус = 1 ₸",
            .kk: "1 бонус = 1 ₸",
            .en: "1 bonus = 1 ₸"
        ],
        "bonus_got_it": [
            .ru: "Понятно",
            .kk: "Түсінікті",
            .en: "Got it"
        ],
        "cart_switch_title": [
            .ru: "Начать новую корзину?",
            .kk: "Жаңа себет бастау керек пе?",
            .en: "Start a new cart?"
        ],
        "cart_switch_message": [
            .ru: "В корзине блюда из «%@». Заказ можно оформить только из одного заведения — чтобы добавить блюдо из «%@», корзину нужно очистить.",
            .kk: "Себетте «%@» тағамдары бар. Тапсырыс тек бір мекемеден беріледі — «%@» тағамын қосу үшін себетті тазалау керек.",
            .en: "Your cart has dishes from “%@”. An order can come from one venue only — to add a dish from “%@”, the cart has to be cleared."
        ],
        "cart_switch_confirm": [
            .ru: "Очистить и добавить",
            .kk: "Тазалап, қосу",
            .en: "Clear and add"
        ],
        "dish_badge_popular": [
            .ru: "Популярное",
            .kk: "Танымал",
            .en: "Popular"
        ],
        "dish_show_more": [
            .ru: "Всё описание",
            .kk: "Толық сипаттама",
            .en: "Show more"
        ],
        "dish_show_less": [
            .ru: "Свернуть",
            .kk: "Жию",
            .en: "Show less"
        ],
        "you_may_like": [
            .ru: "Вам может понравиться",
            .kk: "Сізге ұнауы мүмкін",
            .en: "You may also like"
        ],
        "dish_add": [
            .ru: "Добавить",
            .kk: "Қосу",
            .en: "Add"
        ],
        "dish_choose_options": [
            .ru: "Выберите опции",
            .kk: "Опцияларды таңдаңыз",
            .en: "Choose options"
        ],
        "perk_my_bonuses": [
            .ru: "Мои бонусы",
            .kk: "Менің бонустарым",
            .en: "My bonuses"
        ],
        "perk_cashback": [
            .ru: "Кэшбэк",
            .kk: "Кэшбэк",
            .en: "Cashback"
        ],
        "perk_discounts": [
            .ru: "Скидки",
            .kk: "Жеңілдік",
            .en: "Discounts"
        ],
        "perk_pay_hint": [
            .ru: "Бонусами можно оплатить до %@ заказа · как это работает",
            .kk: "Бонуспен тапсырыстың %@ дейін төлеуге болады · қалай жұмыс істейді",
            .en: "Bonuses can cover up to %@ of an order · how it works"
        ]
    ]
}

// Global helper for concise localized strings
func tr(_ key: String) -> String {
    LocalizationManager.shared.tr(key)
}
