# Fang Delivery — iOS Application (Swift & SwiftUI)

Современное iOS-приложение доставки еды, разработанное с использованием **SwiftUI** в точном соответствии с предоставленным дизайном интерфейса.

---

## 📱 Соответствие дизайну (Screenshots)

1. **Главный экран (Home Screen)**
   - Верхняя панель: выбор адреса доставки (`town, Faisalabad`) с иконкой локации + колокольчик уведомлений.
   - Поисковая строка: `Search restaurants & food...`.
   - Промо-баннер: градиентная оранжевая карточка **«Get 30% OFF on your first order»** с кнопкой **«Order Now»** и бургером.
   - Категории блюд: горизонтальный скролл с иконками (`Pizza 🍕`, `Burger 🍔`, `Wrap 🌯`, `Drinks 🥤`, `Dessert 🍰`) и кнопкой `See All`.
   - Популярные заведения (`Popular Restaurants`): карточки ресторанов с рейтингом (`⭐ 4.6`), временем доставки (`🔥 35 - 40 min`), ценником и кухней (`$$ Burger, Fast Food`), кнопкой избранного (сердечко).

2. **Экран поиска и каталога (Search & Discovery)**
   - Поле поиска ресторанов и блюд с мгновенной фильтрацией.
   - Фильтр-чипы: **All**, **Top Rated**, **Popular**, **Fast Delivery**.
   - Список заведений: The Burger King, Pizza Hut, Domino's, McDonald's.

3. **Экран ресторана (Restaurant Detail)**
   - Hero-баннер заведения с круглыми плавающими кнопками `<` (Назад) и `♡` (В избранное).
   - Информационная шторка: Название, рейтинг `4.6 (5.1k)`, доставка `35 - 40 min`, плашка `Get free delivery on orders above $15`.
   - Табы: **Menu**, **Reviews**, **Info**.
   - Список блюд: **Classic Beef Burger** (`$5.99`, `⭐ 4.6`), Double Bacon Cheese Burger и др. с круглой оранжевой кнопкой `+` для добавления в корзину с виброоткликом и анимацией.

4. **Корзина (Your Cart)**
   - Заголовок `Your Cart` и кнопка `Edit` справа вверху.
   - Список позиций с интерактивным степпером количества (`– 1 +`).
   - Расчёт стоимости:
     - Subtotal: `$15.99`
     - Delivery fee: `$2.00`
     - Discount: `-$2.00` (зелёный цвет)
     - **Total: $12.99**
   - Кнопка перехода к оформлению: **«Proceed to checkout»**.

5. **Оформление заказа (Checkout)**
   - Индикатор шагов оформления: `(1) Delivery — (2) Payment — (3) Review`.
   - Адрес доставки: `Home`, `148, green town, faisalabad`, кнопка `Change`, время `35 - 40 min`.
   - Способы оплаты с радио-кнопками:
     - 💵 `Cash on delivery`
     - 💳 `Pay online` (или Kaspi / Apple Pay)
   - Детализация суммы (`Total: $12.99`).
   - Кнопка **«Place Order»** с экраном подтверждения заказа.

6. **Нижний таббар (Custom Tab Bar)**
   - 5 вкладок: **Home**, **Search**, **Favorites**, **Cart** (с бейджем количества), **Profile**.

---

## 🏗 Архитектура iOS проекта

```
ios/
├── FangDelivery.xcodeproj         # Проект Xcode (генерируется через xcodegen)
├── project.yml                    # Спецификация проекта XcodeGen
└── FangDelivery/
    ├── App/
    │   └── FangDeliveryApp.swift  # Точка входа SwiftUI (@main)
    ├── Theme/
    │   └── AppTheme.swift         # Палитра (#FF5A1F), шрифты, радиусы, тени
    ├── Models/
    │   └── AppModels.swift        # Рестораны, блюда, категории, корзина, заказы
    ├── Services/
    │   ├── APIClient.swift        # REST API клиент к Spring Boot (/api/v1/...)
    │   └── MockData.swift         # Демо-данные из макетов
    ├── ViewModels/
    │   ├── CartManager.swift      # Управление состоянием корзины и расчётами
    │   └── StateManagers.swift    # Избранное и управление адресом доставки
    ├── Components/
    │   ├── UIComponents.swift     # SearchBarView, StepProgressView, QuantityStepper
    │   └── CustomTabBar.swift     # Нижняя навигационная панель
    └── Views/
        ├── Home/                  # Экран 1 (HomeScreen, промо, категории, карточки)
        ├── Search/                # Экран 2 (каталог и фильтры)
        ├── Restaurant/            # Экран 3 (меню заведения)
        ├── Cart/                  # Экран 4 (корзина)
        ├── Checkout/              # Экран 5 (чекаут и экран успеха)
        └── Profile/               # Экран профиля и настроек
```

---

## 🚀 Запуск приложения в Xcode

1. Откройте проект в Xcode:
   ```bash
   open /Users/lawliet/lowlight_delivery/ios/FangDelivery.xcodeproj
   ```
2. Выберите симулятор (например, **iPhone 16 Pro** или **iPhone 15**).
3. Нажмите `Cmd + R` для сборки и запуска.

---

## 🔌 Интеграция с бэкендом (Spring Boot)

Бэкенд скопирован из проекта `MazirApp/fang_backend` в директорию `backend/`:
```bash
cd /Users/lawliet/lowlight_delivery/backend
./mvnw spring-boot:run
```
или через Docker:
```bash
docker compose up -d
```
Приложение автоматически подключается к `http://localhost:8081/api/v1`. При недоступности бэкенда приложение работает в полностью автономном режиме с данными из дизайна.
