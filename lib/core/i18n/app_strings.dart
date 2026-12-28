import 'package:flutter/material.dart';

import '../../features/info/model/info_content.dart';
import '../locale/app_locale_controller.dart';

class AppStrings {
  AppStrings(this.locale);

  final Locale locale;

  bool get _en => locale.languageCode == 'en';

  String get userFallback => _en ? 'User' : 'Пользователь';
  String get loading => '…';

  String get themeLight => _en ? 'Light theme' : 'Светлая тема';
  String get themeDark => _en ? 'Dark theme' : 'Тёмная тема';
  String get notifications => _en ? 'Notifications' : 'Уведомления';

  String get language => _en ? 'Interface language' : 'Язык интерфейса';
  String get languageRu => _en ? 'Russian' : 'Русский';
  String get languageEn => 'English';
  String get userMenu => _en ? 'User menu' : 'Меню пользователя';
  String get logout => _en ? 'Log out' : 'Выйти';
  String get logoutTitle => _en ? 'Log out?' : 'Выйти из аккаунта?';
  String get logoutText => _en
      ? 'Your session will end. You will need to sign in again.'
      : 'Сессия будет завершена. Потом нужно будет снова войти в систему.';
  String get logoutConfirm => _en ? 'Log out' : 'Выйти';
  String get cancel => _en ? 'Cancel' : 'Отмена';

  String get exitAppTitle => _en ? 'Exit the app?' : 'Выйти из приложения?';
  String get exitAppText => _en
      ? 'The app will close. You can open it again anytime.'
      : 'Приложение будет закрыто. Вы сможете открыть его снова в любой момент.';
  String get exitAppConfirm => _en ? 'Exit' : 'Выйти';
  String get brandSubtitle => _en ? 'Internal portal' : 'Внутренний портал';
  String get homeAria =>
      _en ? 'Home · Kosta Legal' : 'На главную · Kosta Legal';

  String get secretSanta => _en ? 'Secret Santa' : 'Тайный Санта';
  String get outlookLogin => _en ? 'Outlook sign-in' : 'Вход в Outlook';
  String get snowfall => _en ? 'Snowfall' : 'Снегопад';

  String get goTo => _en ? 'Open' : 'Перейти';

  String greeting(String key, String name) {
    final prefix = switch (key) {
      'morning' => _en ? 'Good morning' : 'Доброе утро',
      'afternoon' => _en ? 'Good afternoon' : 'Доброго дня',
      _ => _en ? 'Good evening' : 'Добрый вечер',
    };
    return '$prefix, $name';
  }

  String sectionTitle(String id) => switch (id) {
    'daily' => _en ? 'Daily work' : 'Ежедневная работа',
    'finance' => _en ? 'Documents & finance' : 'Документы и финансы',
    'team' => _en ? 'Team & resources' : 'Команда и ресурсы',
    _ => id,
  };

  String get hubSearchHint => _en ? 'Find a section…' : 'Найти раздел…';
  String get hubSearchClear => _en ? 'Clear search' : 'Очистить поиск';
  String get hubSearchEmpty => _en ? 'No sections found' : 'Разделы не найдены';
  String get hubSearchEmptyHint => _en
      ? 'Try another word or reset the filter'
      : 'Попробуйте другое слово или сбросьте фильтр';
  String get hubSearchReset => _en ? 'Show all' : 'Показать все';
  String get hubFilter => _en ? 'Filter sections' : 'Фильтр разделов';
  String get hubFilterCaption => _en ? 'Home' : 'Главная';
  String get hubFilterAll => _en ? 'All sections' : 'Все разделы';
  String hubSectionCount(int count) =>
      _en ? 'Sections: $count' : 'Разделов: $count';
  String get hubCreate => _en ? 'Create' : 'Создать';
  String get hubCreateCaption => _en ? 'Quick action' : 'Быстрое действие';
  String get hubCreateTitle =>
      _en ? 'What would you like to create?' : 'Что создать?';
  String hubCreateLabel(String id) => switch (id) {
    'timeEntry' => _en ? 'Time entry' : 'Запись времени',
    'expense' => _en ? 'Expense request' : 'Заявка на расход',
    'ticket' => _en ? 'IT ticket' : 'IT-заявка',
    'vacation' => _en ? 'Leave request' : 'Заявка на отпуск',
    _ => id,
  };
  String hubCreateHint(String id) => switch (id) {
    'timeEntry' => _en ? 'Log hours on a project' : 'Внести часы по проекту',
    'expense' =>
      _en ? 'Amount, category and receipt' : 'Сумма, категория и чек',
    'ticket' =>
      _en ? 'Describe an issue or a task' : 'Описать проблему или задачу',
    'vacation' =>
      _en ? 'Leave, day off or remote work' : 'Отпуск, day off или удалёнка',
    _ => '',
  };

  String get rulesTitle => _en ? 'Rules' : 'Правила';
  String get rulesSubtitle =>
      _en ? 'Request submission guidelines' : 'Правила оформления заявок';
  String get rulesHeroTitle => _en
      ? 'How to submit requests correctly'
      : 'Как правильно оформлять заявки';
  String get rulesHeroText => _en
      ? 'Guidelines for IT tickets, expenses, leave, and other requests in the system so they are approved and processed faster.'
      : 'Рекомендации по IT-заявкам, расходам, отпускам и другим обращениям в системе — чтобы их быстрее согласовали и обрабатывали.';

  List<InfoContentCard> get rulesCards => [
    InfoContentCard(
      title: _en ? 'Creating an IT ticket' : 'Создание IT-заявки',
      body: _en
          ? 'Open “IT tickets” and create a new request. Enter a subject, a detailed description, priority, and attach files if needed. After submission, the request goes to the IT queue.'
          : 'Откройте раздел «IT-заявки» и создайте новую заявку. Укажите тему, подробное описание, приоритет и при необходимости приложите файлы. После отправки заявка поступает в очередь IT-отдела.',
      icon: Icons.confirmation_number_outlined,
      tone: InfoCardTone.blue,
    ),
    InfoContentCard(
      title: _en ? 'Ticket description' : 'Описание тикета',
      body: _en
          ? 'Describe the issue or task clearly: what happened, where and when, and the outcome you need. Avoid vague phrases like “it does not work” without details.'
          : 'Опишите суть проблемы или задачи понятным языком: что произошло, где и когда, какой результат нужен. Избегайте общих формулировок вроде «не работает» без деталей.',
      icon: Icons.description_outlined,
      tone: InfoCardTone.violet,
    ),
    InfoContentCard(
      title: _en ? 'Priority and status' : 'Приоритет и статус',
      body: _en
          ? 'Set priority based on how urgently work is affected. Monitor the ticket status and respond to IT follow-up questions.'
          : 'Выбирайте приоритет по срочности влияния на работу. Следите за статусом заявки и отвечайте на уточняющие вопросы IT-специалиста.',
      icon: Icons.flag_outlined,
      tone: InfoCardTone.green,
    ),
    InfoContentCard(
      title: _en ? 'Ticket attachments' : 'Вложения к тикету',
      body: _en
          ? 'Attach error screenshots, logs, documents, and other files that help reproduce the issue or clarify the task.'
          : 'Прикрепляйте скриншоты ошибок, логи, документы и другие файлы, которые помогут воспроизвести проблему или понять задачу.',
      icon: Icons.attach_file_rounded,
      tone: InfoCardTone.orange,
    ),
    InfoContentCard(
      title: _en ? 'Expense request' : 'Заявка на расход',
      body: _en
          ? 'In “Expenses”, create a request: enter the date, amount, expense type, project or category (if required), payment purpose, and attach a receipt or payment document. Review the data and submit for approval; if returned for revision, update and submit again.'
          : 'В разделе «Расходы» создайте заявку: укажите дату, сумму, тип расхода, проект или категорию (если нужно), назначение платежа и приложите чек или платёжный документ. Проверьте данные и отправьте на согласование; при возврате на доработку внесите правки и отправьте снова.',
      icon: Icons.account_balance_wallet_outlined,
      tone: InfoCardTone.blue,
    ),
    InfoContentCard(
      title: _en
          ? 'Leave and absence request'
          : 'Заявление на отпуск и отсутствие',
      body: _en
          ? 'In “Vacation schedule”, click “+”, choose the category (annual leave, day off, remote work), period, and approving partner. Review the application text, sign it, and download PDF or Word if needed. Days in the period are calculated automatically.'
          : 'В «Графике отпусков» нажмите «+», выберите категорию (ежегодный отпуск, day off, дистанционный режим), период и партнёра для согласования. Проверьте текст заявления, подпишите его и при необходимости скачайте PDF или Word. Число дней в периоде считается автоматически.',
      icon: Icons.event_available_outlined,
      tone: InfoCardTone.violet,
    ),
  ];

  String get helpTitle => _en ? 'Help' : 'Помощь';
  String get helpHeroTitle => _en ? 'How can we help?' : 'Как мы можем помочь?';
  String get helpHeroText => _en
      ? 'Answers to common office questions: printer setup, Wi‑Fi, a second monitor, and more. If you cannot find an answer, create a ticket.'
      : 'Ответы на частые вопросы по офисным задачам: подключение принтера, Wi‑Fi, второго монитора и другое. Не нашли ответ — создайте тикет.';
  String get helpFaqHeading => _en ? 'Office tasks' : 'Офисные задачи';
  String get helpQuestionLabel => _en ? 'Question' : 'Вопрос';
  String get helpAnswerLabel => _en ? 'Answer' : 'Ответ';

  List<InfoContentCard> get helpCards => [
    InfoContentCard(
      title: _en ? 'How do I connect a printer?' : 'Как подключить принтер?',
      body: _en
          ? 'Create a ticket with the subject “Printer setup”. Specify the printer model, office room, and connection type (USB or network). IT will install drivers and configure printing.'
          : 'Создайте тикет с темой «Подключение принтера». Укажите модель принтера, кабинет и способ подключения (USB или сеть). IT-специалист установит драйверы и настроит печать.',
      icon: Icons.print_outlined,
      tone: InfoCardTone.blue,
    ),
    InfoContentCard(
      title: _en
          ? 'Wi‑Fi will not connect. What should I do?'
          : 'Не подключается Wi‑Fi. Что делать?',
      body: _en
          ? 'Make sure you selected the correct office SSID. If the password does not work or the network is missing, create a “Wi‑Fi issue” ticket with your device and room number.'
          : 'Проверьте, что выбран правильный SSID офисной сети. Если пароль не подходит или сеть не отображается — создайте тикет «Проблема с Wi‑Fi» с указанием устройства и кабинета.',
      icon: Icons.wifi_rounded,
      tone: InfoCardTone.violet,
    ),
    InfoContentCard(
      title: _en
          ? 'How do I connect a second monitor to a laptop?'
          : 'Как подключить второй монитор к ноутбуку?',
      body: _en
          ? 'Connect an HDMI or DisplayPort cable between the laptop and the monitor. In Windows, press Win+P and choose “Duplicate” or “Extend”. If the monitor is not detected, check the cable and graphics drivers, or create a ticket.'
          : 'Подключите кабель HDMI или DisplayPort к разъёмам ноутбука и монитора. В Windows нажмите Win+P и выберите «Дублировать» или «Расширить». Если монитор не определяется — проверьте кабель и драйверы видеокарты, при необходимости создайте тикет.',
      icon: Icons.desktop_windows_outlined,
      tone: InfoCardTone.green,
    ),
    InfoContentCard(
      title: _en
          ? 'How do I get access to a system or folder?'
          : 'Как получить доступ к системе или папке?',
      body: _en
          ? 'Create an “Access request” ticket with the system or folder path and a business justification. The request is approved by your manager, then IT grants access.'
          : 'Создайте тикет «Выдача доступа» с указанием системы или пути к папке и обоснованием. Запрос согласуется с руководителем, после чего доступ выдаётся IT-отделом.',
      icon: Icons.vpn_key_outlined,
      tone: InfoCardTone.orange,
    ),
    InfoContentCard(
      title: _en
          ? 'How do I order office supplies or toner cartridges?'
          : 'Как заказать канцтовары или картриджи?',
      body: _en
          ? 'Submit a ticket for “Office supplies” or “Toner replacement”. Specify the item, quantity, and room. Requests are processed in the order received.'
          : 'Оформите тикет «Заявка на канцтовары» или «Замена картриджа». Укажите наименование, количество и кабинет. Заявки обрабатываются в порядке поступления.',
      icon: Icons.inventory_2_outlined,
      tone: InfoCardTone.blue,
    ),
    InfoContentCard(
      title: _en
          ? 'Who should I contact for other issues?'
          : 'Куда обращаться при других проблемах?',
      body: '',
      icon: Icons.mail_outline_rounded,
      tone: InfoCardTone.violet,
      mailto: 'zumerov@kostalegal.com',
    ),
  ];

  static AppStrings of(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return AppStrings(locale);
  }

  static AppStrings fromController(AppLocaleController controller) =>
      AppStrings(controller.locale);
}
