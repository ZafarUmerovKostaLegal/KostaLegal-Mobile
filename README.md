# Kosta Legal

Flutter-приложение корпоративного портала Kosta Legal.

## Запуск

1. Создайте `.env` по образцу `.env.example` и укажите параметры корпоративной конфигурации.
2. Выполните `flutter pub get` и `flutter run`.

`.env` — ресурс приложения, содержимое доступно в APK. В нём должны быть
только клиентские настройки, без серверных секретов.

## Архитектура

- `lib/main.dart` запускает Flutter и собирает приложение. `lib/app` отвечает
  за жизненный цикл приложения и сессии, локаль и тему.
- `lib/core/di/modules` связывает контракты с реализациями. `lib/core/router`
  собирает маршруты, а проверка состояния сессии тестируется отдельно.
- `lib/features/<feature>/domain` содержит сущности, правила и контракты
  репозиториев и не импортирует Flutter, UI или транспорт.
- `data` реализует контракты домена и преобразует данные внешних API и
  хранилищ. Этот слой не импортирует UI.
- `presentation` отображает состояния, передаёт пользовательские действия
  в BLoC и компонует виджеты. Зависимости экрана передаются через
  конструктор или область соответствующего маршрута; модули не обращаются к
  глобальному DI-контейнеру.

Автоматическая проверка границ: `test/architecture/layer_boundaries_test.dart`.

## iOS-оформление

На iOS приложение использует отдельный Cupertino-вид, на остальных платформах —
Material. Выбор делает `AppPlatform.isCupertino` (`lib/core/platform`).

- `core/theme/cupertino_theme.dart` — системный шрифт, цвета и формы iOS.
- `core/widgets/liquid_glass.dart` и `shaders/liquid_glass.frag` — жидкое
  стекло. Преломление работает на Impeller, без него остаётся размытие.
- В экранах вместо Material-виджетов берите `AppIcon`, `AppSpinner`, `AppFab`,
  `AppSegmentedControl`, `showAppDatePicker`, `showAppDateRangePicker`,
  `showAppTimePicker` и конструкторы `.adaptive`. Новую иконку `Icons.*`
  добавляйте в соответствия `app_icon.dart`, иначе на iOS останется Material.

## Проверки

```shell
flutter analyze --no-fatal-infos
flutter test
flutter build apk --debug
```

## CI/CD (Codemagic)

Конфигурация — `codemagic.yaml`:

- `checks` — `flutter analyze` и `flutter test` на каждый push и pull request.
- `android-release` — подписанные AAB и APK по тегу `v*`.
- `ios-release` — IPA с загрузкой в TestFlight по тегу `v*`.

Настройка в Codemagic (Team settings / приложение):

1. Группа переменных `kosta_legal_env`: `GATEWAY_BASE_URL`, `AZURE_TENANT_ID`,
   `AZURE_CLIENT_ID`, `AUTH_REDIRECT_URI`, `APP_STORE_APPLE_ID`. Из них при
   сборке создаётся `.env`.
2. Code signing identities → Android keystores: ключ с reference name
   `kosta_legal_keystore`. Signature Hash этого ключа нужно зарегистрировать
   в Azure и указать в `AUTH_REDIRECT_URI`.
3. Integrations → App Store Connect: API-ключ с именем `Kosta Legal ASC`.
4. Code signing identities → iOS: сертификат Apple Distribution и профиль
   App Store для `com.kostalegal.tickets`.

Номер сборки берётся из `BUILD_NUMBER` (Android) и последнего номера в
TestFlight (iOS), версия — из `pubspec.yaml`.

Автоматические тесты используют подмены API и хранилищ; для их запуска
не нужны доступ к корпоративному серверу и вход через Microsoft.
