// Английский перевод интерфейса. Ключ — русская строка из кода.
// Строки без перевода показываются по-русски.
const kEn = <String, String>{
  '  · безлимит':
      '  · unlimited',
  '  из {0}':
      '  of {0}',
  ' · {0} не отвечают':
      ' · {0} not responding',
  ' · от {0} мс':
      ' · from {0} ms',
  ' — трафик идёт мимо VPN':
      ' — traffic bypasses the VPN',
  '6–8 цифр':
      '6–8 digits',
  'Android любит экономить батарею и останавливать приложения в фоне. Разрешите Nexus работать без ограничений и показывать уведомление о подключении.':
      'Android likes to save battery by stopping apps in the background. Let Nexus run without restrictions and show the connection notification.',
  'Android может отключать VPN в фоне — разрешите Nexus работать без ограничений':
      'Android may stop the VPN in the background — let Nexus run without restrictions',
  'Android не даёт поставить старую версию поверх новой. Скопируйте подписки, удалите Nexus, скачайте нужную версию со страницы релиза и вставьте подписки обратно.':
      'Android won\'t install an older version over a newer one. Copy your subscriptions, uninstall Nexus, download the version you need from the release page and paste the subscriptions back.',
  'Ctrl+Alt+N уже занята другой программой — закройте её и включите снова':
      'Ctrl+Alt+N is taken by another program — close it and turn this on again',
  'DNS':
      'DNS',
  'GitHub ответил {0}':
      'GitHub responded {0}',
  'GitHub ответил {0} на {1}':
      'GitHub responded {0} to {1}',
  'HTTP · без шифрования':
      'HTTP · not encrypted',
  'HTTP · закрыт':
      'HTTP · locked',
  'IP выхода: {0}{1}':
      'Exit IP: {0}{1}',
  'IP для сайтов':
      'IP seen by websites',
  'Kill switch: блокировка снята':
      'Kill switch: block removed',
  'Kill switch: трафик мимо туннеля заблокирован':
      'Kill switch: traffic outside the tunnel is blocked',
  'Nexus · Авто':
      'Nexus · Auto',
  'Nexus включает режим TUN: весь трафик Mac пойдёт через VPN.':
      'Nexus is turning on TUN mode: all Mac traffic will go through the VPN.',
  'Nexus на телефоне откроется сам — выберите подписку и нажмите «Отправить».':
      'Nexus on your phone opens by itself — pick a subscription and tap “Send”.',
  'Nexus сам держит соединение через самый быстрый сервер подписки и незаметно переходит на другой, если этот упал':
      'Nexus keeps you on the fastest server of the subscription and quietly switches to another one if it goes down',
  'Nexus снимает блокировку интернета (kill switch).':
      'Nexus is removing the internet block (kill switch).',
  'Nexus стартует свёрнутым в трей':
      'Nexus starts minimized to the tray',
  'Nexus установит выбранную версию и перезапустится. Подписки и настройки сохранятся. Текущую версию автоматически предлагать не будем — только более новые.':
      'Nexus will install the selected version and restart. Subscriptions and settings are kept. The current version won\'t be offered automatically again — only newer ones.',
  'PIN-код':
      'PIN',
  'PIN-код включён. Его не восстановить — если забудете, поможет только «Сбросить всё»':
      'PIN is on. It cannot be recovered — if you forget it, only "Reset everything" helps',
  'PIN-код не восстановить. Можно стереть все подписки, серверы и настройки — потом добавьте подписку заново (ссылка есть у вашего VPN-сервиса).':
      'The PIN can\'t be recovered. You can erase all subscriptions, servers and settings, then add your subscription again (your VPN service has the link).',
  'PIN-коды не совпадают':
      'PINs don\'t match',
  'QR-код на телевизоре устарел — откройте «Добавить» на телевизоре заново и отсканируйте новый.':
      'The QR code on the TV has expired — open “Add” on the TV again and scan the new one.',
  'SOCKS-прокси с паролем':
      'Password-protected SOCKS proxy',
  'Telegram Desktop не всегда использует системный прокси — добавим ему прокси Nexus':
      'Telegram Desktop doesn\'t always use the system proxy — we\'ll add the Nexus proxy to it',
  'Telegram не установлен':
      'Telegram is not installed',
  'VPN включён в другом приложении — Nexus отключился. Нажмите «Подключить», чтобы вернуть его':
      'A VPN was turned on in another app — Nexus disconnected. Tap “Connect” to get it back',
  'VPN оборвался — интернет заблокирован, чтобы ничего не ушло мимо':
      'The VPN dropped — internet is blocked so nothing leaks around it',
  'VPN остановлен: {0}':
      'VPN stopped: {0}',
  'VPN подключён, но сайты не открываются — переподключитесь или выберите другой сервер.':
      'The VPN is connected but websites don\'t open — reconnect or pick another server.',
  'VPN, который думает за вас':
      'A VPN that thinks for you',
  'Windows не дал прав администратора — TUN не включён':
      'Windows didn\'t grant administrator rights — TUN is not enabled',
  'https://… или vless://…':
      'https://… or vless://…',
  'macOS не дал изменить прокси: нужна учётная запись администратора':
      'macOS didn\'t allow changing the proxy: an administrator account is required',
  '{0} {1} назад':
      '{0} {1} ago',
  '{0} · без лимита':
      '{0} · no limit',
  '{0} Б':
      '{0} B',
  '{0} Мбит/с':
      '{0} Mbps',
  '{0} из {1}':
      '{0} of {1}',
  '{0} мин':
      '{0} min',
  '{0} мс':
      '{0} ms',
  '{0} мс через туннель':
      '{0} ms through the tunnel',
  '{0} не принимает настройки Nexus — обновление отменено, остаётся прежнее ядро':
      '{0} doesn\'t accept Nexus settings — update cancelled, keeping the current core',
  '{0} недоступен — возможно, его блокирует провайдер':
      '{0} is unreachable — your ISP may be blocking it',
  '{0} пропущена после отката':
      '{0} skipped after rollback',
  '{0} работает по UDP — проверяется подключением':
      '{0} uses UDP — checked by connecting',
  '{0} с':
      '{0} s',
  '{0} серв.':
      '{0} servers',
  '{0} ч {1} мин':
      '{0} h {1} min',
  '{0} через VPN':
      '{0} via VPN',
  '{0} — пока Nexus работает через системный прокси':
      '{0} — Nexus is using the system proxy for now',
  '{0}/с':
      '{0}/s',
  '{0}:{1} · порт открыт · {2}':
      '{0}:{1} · port open · {2}',
  '{0}:{1} не отвечает — сервер выключен или заблокирован':
      '{0}:{1} doesn\'t respond — the server is down or blocked',
  '«{0}» и все её серверы будут удалены.':
      '“{0}” and all its servers will be removed.',
  '«{0}» не отвечает — переключаюсь на «{1}»':
      '“{0}” is not responding — switching to “{1}”',
  '· текущая':
      '· current',
  'АКТИВЕН':
      'ACTIVE',
  'Абсолютно всё идёт через сервер Nexus':
      'Absolutely everything goes through the Nexus server',
  'Авто':
      'Auto',
  'Автовыбор при сбое':
      'Auto-switch on failure',
  'Автообновление ядра':
      'Auto-update core',
  'Автоподключение':
      'Auto-connect',
  'Б':
      'B',
  'Банки и Госуслуги работают напрямую, остальное — через VPN':
      'Banks and Gosuslugi work directly, everything else via the VPN',
  'Без PIN никто не откроет Nexus и не увидит ключи и подписки. Подключение кнопкой в шторке и виджетом работает и так':
      'Without the PIN nobody can open Nexus or see keys and subscriptions. The quick tile and widget still work',
  'Без PIN никто не откроет окно Nexus и не увидит ключи и подписки. Подключение из трея и по Ctrl+Alt+N работает и так':
      'Without the PIN nobody can open the Nexus window or see keys and subscriptions. The tray menu and Ctrl+Alt+N still work',
  'Бессрочно':
      'No expiry',
  'Бета-версии':
      'Beta versions',
  'Блокировать рекламу':
      'Block ads',
  'Блокировка kill switch не снята — нужны права администратора{0}':
      'Kill switch block not removed — administrator rights required{0}',
  'Блокировка не снята — нужен пароль администратора. Перезагрузка Mac тоже её снимает':
      'Block not removed — administrator password required. Restarting the Mac also removes it',
  'Более ранних версий пока нет':
      'No earlier versions yet',
  'Больше {0} приложений: банки, Госуслуги, VK, Яндекс, маркетплейсы. Список обновляется сам':
      'Over {0} apps: banks, Gosuslugi, VK, Yandex, marketplaces. The list updates itself',
  'Брандмауэр Windows выключен — kill switch не может блокировать трафик':
      'Windows Firewall is off — the kill switch can\'t block traffic',
  'Браузеры и программы {0} автоматически пойдут через Nexus. Программы, которые не смотрят на системный прокси (игры, часть мессенджеров, звонки), идут напрямую — для них включите TUN':
      'Browsers and {0} apps go through Nexus automatically. Apps that ignore the system proxy (games, some messengers, calls) connect directly — turn on TUN for those',
  'Будет добавлен сервер {0}.':
      'Server {0} will be added.',
  'Будут удалены все подписки, серверы и настройки.':
      'All subscriptions, servers and settings will be deleted.',
  'Буфер обмена пуст':
      'Clipboard is empty',
  'Быстрая':
      'Fast',
  'В QR-коде нет текста':
      'The QR code has no text',
  'В архиве нет {0}':
      'The archive has no {0}',
  'В архиве обновления нет Nexus.app':
      'The update archive has no Nexus.app',
  'В избранное':
      'Add to favorites',
  'В копии — ваши подписки и ключи серверов. Придумайте пароль не короче 8 символов.':
      'The backup holds your subscriptions and server keys. Choose a password of at least 8 characters.',
  'В настройках VPN выберите Nexus и включите «Постоянная VPN» и «Блокировать соединения без VPN»':
      'In VPN settings, choose Nexus and turn on “Always-on VPN” and “Block connections without VPN”',
  'В подписке не найдено ни одного сервера':
      'No servers found in the subscription',
  'В подписке только серверы {0} — ядро Xray их не поддерживает':
      'The subscription only has {0} servers — the Xray core doesn\'t support them',
  'В режиме TUN системный прокси не нужен — HTTP-прокси закрыт паролем, им пользуется только Nexus':
      'In TUN mode the system proxy isn\'t needed — the HTTP proxy is password-protected and used only by Nexus',
  'В релизе {0} нет сборки для этой системы':
      'Release {0} has no build for this system',
  'В релизе нет файла для этого устройства':
      'The release has no file for this device',
  'В системе нет /dev/net/tun — режим TUN недоступен':
      'The system has no /dev/net/tun — TUN mode is unavailable',
  'Введите PIN-код':
      'Enter PIN',
  'Введите пароль':
      'Enter the password',
  'Вернуть в режим «Авто»':
      'Return to Auto mode',
  'Вернуть исходное':
      'Restore original',
  'Версия':
      'Version',
  'Версия {0}':
      'Version {0}',
  'Весь трафик':
      'All traffic',
  'Весь трафик iPhone идёт через Nexus':
      'All iPhone traffic goes through Nexus',
  'Весь трафик телефона идёт через Nexus':
      'All phone traffic goes through Nexus',
  'Весь трафик через VPN':
      'All traffic through the VPN',
  'Включён, но Nexus запущен без прав администратора — работает системный прокси':
      'On, but Nexus is running without administrator rights — the system proxy is used',
  'Вместо списка серверов пришла веб-страница — проверьте, что это ссылка на подписку, а не на сайт':
      'A web page came back instead of a server list — make sure this is a subscription link, not a website',
  'Внимание: трафик идёт мимо VPN':
      'Warning: traffic is bypassing the VPN',
  'Восстановить':
      'Restore',
  'Восстановлено: подписок {0}, серверов {1}, настройки':
      'Restored: {0} subscriptions, {1} servers, settings',
  'Все':
      'All',
  'Все настройки':
      'All settings',
  'Все приложения через VPN':
      'All apps through the VPN',
  'Все программы через Nexus, как VPN на телефоне. Нужны права администратора':
      'All programs through Nexus, like a VPN on a phone. Requires administrator rights',
  'Все программы через Nexus, как VPN на телефоне. Один раз попросит пароль, чтобы дать ядру право управлять сетью':
      'All apps through Nexus, like a VPN on a phone. Asks for your password once to let the core manage the network',
  'Все программы через Nexus, как VPN на телефоне. При подключении macOS спросит пароль администратора':
      'All apps through Nexus, like a VPN on a phone. macOS will ask for an administrator password when connecting',
  'Всегда напрямую':
      'Always direct',
  'Всегда через VPN':
      'Always through VPN',
  'Всего':
      'Total',
  'Вставить из буфера обмена':
      'Paste from clipboard',
  'Вставить ссылку':
      'Paste link',
  'Вставьте ссылку из бота NEXUS':
      'Paste the link from the NEXUS bot',
  'Всё работает.':
      'Everything works.',
  'Вход по PIN-коду':
      'PIN lock',
  'Вход по PIN-коду выключен':
      'PIN lock is off',
  'Выберите программы, которые всегда идут через VPN или напрямую':
      'Choose programs that always go via the VPN or directly',
  'Выберите сайты, которые всегда идут через VPN или напрямую':
      'Choose sites that always go through the VPN or directly',
  'Выберите сервер в списке':
      'Choose a server from the list',
  'Выбран: {0}':
      'Selected: {0}',
  'Выбрать подписку в Nexus':
      'Choose a subscription in Nexus',
  'Выход':
      'Quit',
  'ГБ':
      'GB',
  'Гео-база {0} не прошла проверку и пропущена':
      'Geo database {0} failed verification and was skipped',
  'Главная':
      'Home',
  'Горячая клавиша Ctrl+Alt+N':
      'Hotkey Ctrl+Alt+N',
  'Госуслуги не открываются':
      'Gosuslugi doesn\'t open',
  'Готовлю {0}…':
      'Preparing {0}…',
  'Готово':
      'Done',
  'Готово к установке':
      'Ready to install',
  'Готово — смотрите на телевизор':
      'Done — check your TV',
  'Готово: серверов — {0}':
      'Done: {0} servers',
  'ДЕНЬ':
      'DAY',
  'ДНЕЙ':
      'DAYS',
  'ДНЯ':
      'DAYS',
  'Дальше':
      'Next',
  'Данные':
      'Data',
  'Держать соединение':
      'Keep connection alive',
  'Для режима TUN нужен pkexec (polkit), чтобы один раз установить ядро с правом управления сетью':
      'TUN mode needs pkexec (polkit) to install the core with network permissions once',
  'Для этого процессора ядро обновляется вместе с приложением':
      'On this processor the core is updated together with the app',
  'До {0}':
      'Until {0}',
  'Добавить':
      'Add',
  'Добавить подписку':
      'Add subscription',
  'Добавить подписку?':
      'Add subscription?',
  'Добавить сервер?':
      'Add server?',
  'Добавлено подписок: {0} из {1}':
      'Subscriptions added: {0} of {1}',
  'Добавлено серверов: {0}':
      'Servers added: {0}',
  'Добавлены вручную':
      'Added manually',
  'Добавьте подписку':
      'Add a subscription',
  'Добавьте подписку из бота — серверы появятся здесь':
      'Add a subscription from the bot — servers will appear here',
  'Доступ к Nexus':
      'Access to Nexus',
  'Доступна {0}':
      '{0} available',
  'Доступно обновление':
      'Update available',
  'Если VPN оборвётся, браузеры и программы, которые ходят через системный прокси, останутся без интернета, а не пойдут напрямую. Остальные программы защищает только режим TUN':
      'If the VPN drops, browsers and apps that use the system proxy lose internet instead of connecting directly. Other apps are covered only by TUN mode',
  'Если основной адрес подписки заблокируют, Nexus обновит её с запасного. По одному https-адресу в строке — их даёт ваш VPN-сервис.':
      'If the main subscription address gets blocked, Nexus updates it from a backup one. One https address per line — your VPN service provides them.',
  'Если провайдер блокирует подключение к серверу: Nexus режет первый пакет на части, и его сложнее распознать. Подключение чуть медленнее':
      'If your provider blocks connections to the server: Nexus splits the first packet into pieces so it\'s harder to detect. Connecting is a bit slower',
  'Если сервер не пропускает трафик, Nexus сам переключится на следующий':
      'If a server doesn\'t pass traffic, Nexus switches to the next one by itself',
  'Ещё':
      'More',
  'Ещё раз':
      'Repeat',
  'Журнал':
      'Log',
  'Журнал пуст':
      'Log is empty',
  'Журнал ядра':
      'Core log',
  'Забыли PIN-код?':
      'Forgot PIN?',
  'Загружено {0} — применится при следующем подключении':
      'Downloaded {0} — applies on next connection',
  'Загрузка':
      'Download',
  'Загрузка {0}%':
      'Downloading {0}%',
  'Загрузка не удалась (код {0})':
      'Download failed (code {0})',
  'Загрузка остановилась — проверьте интернет и повторите':
      'The download stalled — check your internet and try again',
  'Задержка':
      'Latency',
  'Закрыть':
      'Close',
  'Запасные адреса':
      'Backup addresses',
  'Запасные адреса ({0})':
      'Backup addresses ({0})',
  'Запасные адреса: {0}':
      'Backup addresses: {0}',
  'Запрет скриншотов и размытие в списке недавних приложений':
      'Blocks screenshots and blurs the app in recent apps',
  'Запросы зашифрованы и идут через сервер. AdGuard дополнительно отсекает рекламу на уровне DNS':
      'Queries are encrypted and go through the server. AdGuard also blocks ads at the DNS level',
  'Запуск':
      'Startup',
  'Запуск ядра: {0}':
      'Starting core: {0}',
  'Запуск: {0}':
      'Starting: {0}',
  'Запускать вместе с {0}':
      'Launch with {0}',
  'Защита':
      'Protection',
  'ИСТЕКЛА':
      'EXPIRED',
  'Избранное':
      'Favorites',
  'Измените запрос поиска':
      'Change your search',
  'Интернет':
      'Internet',
  'Интернет есть, но имена сайтов не находятся — переподключите Wi-Fi или перезагрузите роутер.':
      'There\'s internet, but site names don\'t resolve — reconnect Wi-Fi or restart the router.',
  'Использовано {0}% трафика подписки':
      '{0}% of subscription traffic used',
  'Истекла':
      'Expired',
  'Источник обновлений не задан в сборке':
      'No update source configured in this build',
  'КБ':
      'KB',
  'Как в подписке':
      'As in subscription',
  'Как в системе':
      'System default',
  'Какую подписку отправить?':
      'Which subscription to send?',
  'Канал не отвечает — переподключаюсь…':
      'Connection not responding — reconnecting…',
  'Ключ скопирован · буфер очистится через 2 мин':
      'Key copied · clipboard clears in 2 min',
  'Ключи зашифрованы, реклама и трекеры блокируются':
      'Keys are encrypted, ads and trackers are blocked',
  'Кнопка «закрыть» прячет окно, VPN продолжает работать. Выйти можно из меню значка в трее':
      'The close button hides the window, the VPN keeps running. Quit from the tray icon menu',
  'Контрольная сумма не совпала — обновление отменено':
      'Checksum mismatch — update cancelled',
  'Контрольная сумма ядра не совпала — обновление отменено':
      'Core checksum mismatch — update cancelled',
  'Копия повреждена':
      'The backup is corrupted',
  'Копия повреждена — скопируйте её целиком':
      'The backup is corrupted — copy it in full',
  'Лимит устройств подписки исчерпан — отключите старое устройство в боте или попросите увеличить лимит':
      'The subscription\'s device limit is reached — remove an old device in the bot or ask for a higher limit',
  'Личный кабинет':
      'Account',
  'Локальный прокси':
      'Local proxy',
  'МБ':
      'MB',
  'Маршрутизация':
      'Routing',
  'Маскировка соединения':
      'Connection masking',
  'На открывшейся странице нажмите «Выбрать подписку в Nexus» — или вставьте ссылку из бота':
      'On the page that opens, tap “Choose a subscription in Nexus” — or paste the link from the bot',
  'На этом телефоне ещё нет подписок. Добавьте подписку в Nexus на телефоне — и отправьте её на телевизор.':
      'There are no subscriptions on this phone yet. Add one in Nexus on your phone, then send it to the TV.',
  'Наведите камеру на QR подписки или ключа':
      'Point the camera at a subscription or key QR code',
  'Надёжная':
      'Reliable',
  'Нажмите «Отправить» — подписка появится здесь':
      'Tap “Send” — the subscription will appear here',
  'Нажмите «Установить» — скачаем и проверим':
      'Tap “Install” — we\'ll download and verify it',
  'Нажмите кнопку — на экране появится QR-код. Отсканируйте его камерой телефона с Nexus и выберите подписку, которую отправить на телевизор.':
      'Press the button and a QR code will appear. Scan it with the camera of a phone that has Nexus and choose the subscription to send to the TV.',
  'Нажмите, чтобы подключиться':
      'Tap to connect',
  'Название подписки':
      'Subscription name',
  'Название сервера':
      'Server name',
  'Найдёт, что не работает: интернет, сервер, сайты через VPN':
      'Finds what\'s broken: internet, server, sites via VPN',
  'Напрямую автоматически':
      'Direct automatically',
  'Настройки':
      'Settings',
  'Начать':
      'Get started',
  'Не использовать в режиме «Авто»':
      'Don\'t use in Auto mode',
  'Не короче 4 цифр':
      'At least 4 digits',
  'Не короче 6 цифр':
      'At least 6 digits',
  'Не короче 8 символов':
      'At least 8 characters',
  'Не найдено ни одной поддерживаемой ссылки':
      'No supported links found',
  'Не найдено ядро {0} рядом с программой. Переустановите Nexus из архива целиком.':
      'Core {0} not found next to the program. Reinstall Nexus from the full archive.',
  'Не обновляется':
      'Not updating',
  'Не подключено':
      'Not connected',
  'Не удалось включить kill switch: {0}':
      'Couldn\'t enable kill switch: {0}',
  'Не удалось загрузить ни одну подписку':
      'Couldn\'t load any subscription',
  'Не удалось запустить ядро: {0}':
      'Couldn\'t start the core: {0}',
  'Не удалось измерить скорость':
      'Couldn\'t measure the speed',
  'Не удалось открыть системную связку ключей — подписки не загружены. Разблокируйте её (или войдите в систему заново) и перезапустите Nexus':
      'Couldn\'t open the system keyring — subscriptions weren\'t loaded. Unlock it (or sign in again) and restart Nexus',
  'Не удалось открыть установщик':
      'Couldn\'t open the installer',
  'Не удалось отправить. Окно добавления на телевизоре должно быть открыто, а телефон — в той же сети Wi-Fi.':
      'Couldn\'t send. Keep the Add window open on your TV and make sure the phone is on the same Wi-Fi.',
  'Не удалось подготовить ядро в {0}: {1}':
      'Couldn\'t prepare the core in {0}: {1}',
  'Не удалось подготовить ядро для TUN{0}':
      'Couldn\'t prepare the core for TUN{0}',
  'Не удалось подключиться за 30 секунд':
      'Couldn\'t connect within 30 seconds',
  'Не удалось построить QR-код — скопируйте ссылку':
      'Couldn\'t build a QR code — copy the link',
  'Не удалось применить обновление ядра: {0}':
      'Couldn\'t apply the core update: {0}',
  'Не удалось проверить файлы релиза':
      'Couldn\'t verify the release files',
  'Не удалось прочитать настройки брандмауэра Windows':
      'Couldn\'t read Windows Firewall settings',
  'Не удалось разобрать ни один сервер подписки':
      'Couldn\'t parse any server in the subscription',
  'Не удалось разобрать ссылки из подписки':
      'Couldn\'t parse the links in the subscription',
  'Не удалось распаковать обновление: {0}':
      'Couldn\'t unpack the update: {0}',
  'Не удалось расшифровать сохранённые подписки — они не загружены. Перезапустите устройство; если не поможет — «Сбросить всё» в настройках и добавьте подписку заново':
      'Couldn\'t decrypt the saved subscriptions, so they weren\'t loaded. Restart the device; if that doesn\'t help, use "Reset everything" in Settings and add the subscription again',
  'Не удалось снять блокировку kill switch: {0}':
      'Couldn\'t remove kill switch block: {0}',
  'Не удалось узнать последнюю версию (код {0})':
      'Couldn\'t get the latest version (code {0})',
  'Не удалось установить kill switch':
      'Couldn\'t install kill switch',
  'Не удалось установить защищённое соединение с сервером подписки — похоже, адрес блокирует провайдер. Подключитесь к VPN и повторите':
      'Couldn\'t establish a secure connection to the subscription server — your provider seems to block it. Connect to the VPN and try again',
  'Не удаётся подключиться к «{0}». Попробуйте другой сервер':
      'Can\'t connect to “{0}”. Try another server',
  'Неверный PIN-код':
      'Wrong PIN',
  'Неверный пароль':
      'Wrong password',
  'Неоновый закат':
      'Neon Sunset',
  'Нет интернета даже без VPN — проверьте Wi-Fi или мобильные данные.':
      'No internet even without the VPN — check Wi-Fi or mobile data.',
  'Нет контрольной суммы для {0}':
      'No checksum for {0}',
  'Нет подписок':
      'No subscriptions',
  'Нет разрешения на VPN — разрешите его в системном окне':
      'No VPN permission — allow it in the system dialog',
  'Нет сети — подключусь, как только появится интернет':
      'No network — I\'ll connect as soon as the internet is back',
  'Нет соединения':
      'No connection',
  'Нет файла wintun.dll рядом с ядром — режим TUN недоступен, работаю через системный прокси. Переустановите Nexus':
      'wintun.dll is missing next to the core — TUN mode is unavailable, using the system proxy. Reinstall Nexus',
  'Ни один сервер не отвечает — проверьте интернет или подписку':
      'No server is responding — check your internet or subscription',
  'Ничего не найдено':
      'Nothing found',
  'Новое ядро не запустилось — интернет заблокирован (kill switch). Нажмите «Отключить», чтобы снять блокировку':
      'The new core didn\'t start — internet is blocked (kill switch). Tap “Disconnect” to remove the block',
  'Новые версии берутся с GitHub XTLS/Xray-core':
      'New versions come from GitHub XTLS/Xray-core',
  'Новые версии приходят с GitHub':
      'New versions come from GitHub',
  'Новый PIN-код':
      'New PIN',
  'Нужны права администратора':
      'Administrator rights required',
  'О приложении':
      'About',
  'ОСТАЛОСЬ {0} {1}':
      '{0} {1} LEFT',
  'ОТКЛЮЧИТЬ':
      'DISCONNECT',
  'Обновить':
      'Refresh',
  'Обновить все':
      'Refresh all',
  'Обновление «{0}»: {1}':
      'Updating “{0}”: {1}',
  'Обновления Nexus':
      'Nexus updates',
  'Обновлено до {0}':
      'Updated to {0}',
  'Обновляется вместе с приложением':
      'Updated together with the app',
  'Обновлять подписки':
      'Update subscriptions',
  'Обновляются автоматически при запуске':
      'Updated automatically on launch',
  'Обновлённое ядро не принимает настройки — вернул прежнее. Подключитесь ещё раз':
      'The updated core doesn\'t accept the settings — restored the previous one. Connect again',
  'Остановить проверку скорости':
      'Stop the speed test',
  'Отдача':
      'Upload',
  'Откатить':
      'Roll back',
  'Откатить версию':
      'Roll back version',
  'Откатить на {0}?':
      'Roll back to {0}?',
  'Отключение…':
      'Disconnecting…',
  'Отключено':
      'Disconnected',
  'Отключите для Nexus экономию батареи, чтобы VPN не обрывался':
      'Turn off battery saving for Nexus so the VPN doesn\'t drop',
  'Отключить':
      'Disconnect',
  'Откройте страницу заново по QR-коду с телевизора':
      'Open this page again from the QR code on your TV',
  'Открыть':
      'Open',
  'Открыть Nexus':
      'Open Nexus',
  'Отмена':
      'Cancel',
  'Отправить':
      'Send',
  'Отправить на телевизор':
      'Send to TV',
  'Отправлено — подписка появится на телевизоре':
      'Sent — the subscription will appear on the TV',
  'Отправляю…':
      'Sending…',
  'Отсканируйте QR-код камерой телефона':
      'Scan the QR code with your phone\'s camera',
  'Отчёт для поддержки':
      'Report for support',
  'Отчёт скопирован — отправьте его в поддержку. Ключей и ссылок подписок в нём нет':
      'Report copied — send it to support. It contains no keys or subscription links',
  'Оформление':
      'Appearance',
  'Очищать буфер обмена':
      'Clear clipboard',
  'Ошибка':
      'Error',
  'Ошибка инициализации ядра: {0}':
      'Core initialization error: {0}',
  'Пара минут — и всё настроено. Вот что вы получаете:':
      'A couple of minutes and you\'re all set. Here\'s what you get:',
  'Пароли не совпадают':
      'Passwords don\'t match',
  'Пароль':
      'Password',
  'Пароль для копии':
      'Backup password',
  'Пароль на SOCKS-вход Nexus; Telegram получит его кнопкой ниже. HTTP-вход для системного прокси остаётся без пароля':
      'A password on the Nexus SOCKS port; Telegram gets it with the button below. The HTTP port for the system proxy stays without a password',
  'Пароль от копии':
      'Backup password',
  'Пароль — не короче 8 символов':
      'Password — at least 8 characters',
  'Паузы между всеми частями: надёжнее против умных фильтров, соединение открывается на ~0,2 с дольше':
      'Pauses between all pieces: more reliable against smart filters, connections open ~0.2 s slower',
  'Паузы только между первыми частями: соединение открывается на ~0,05 с дольше. Если сервер перестал подключаться — выберите «Надёжная»':
      'Pauses only between the first pieces: connections open ~0.05 s slower. If the server stops connecting, choose "Reliable"',
  'Перезапуск не удался: {0}':
      'Restart failed: {0}',
  'Перезапустить':
      'Restart',
  'Переименовать':
      'Rename',
  'Переподключаться при обрыве и раз в 45 секунд проверять, что трафик идёт':
      'Reconnect on drops and check every 45 seconds that traffic flows',
  'Переподключить':
      'Reconnect',
  'Платформа':
      'Platform',
  'По одной программе в строке — имя файла, как в Диспетчере задач (Discord.exe). Лучше всего работает в режиме TUN.':
      'One program per line — the file name as in Task Manager (Discord.exe). Works best in TUN mode.',
  'По одному сайту или IP в строке. Поддомены входят автоматически: «ozon.ru» — это и «www.ozon.ru». Свои правила важнее режима маршрутизации.':
      'One site or IP per line. Subdomains are included automatically: “ozon.ru” also covers “www.ozon.ru”. Your rules take priority over the routing mode.',
  'По этой ссылке получают все серверы подписки и тратят её трафик. Делитесь только с теми, кому доверяете, и если владелец подписки не против.':
      'This link gives access to all servers of the subscription and uses its traffic. Share only with people you trust, and only if the subscription owner agrees.',
  'Повторить':
      'Retry',
  'Поддержка':
      'Support',
  'Поделиться (QR)':
      'Share (QR)',
  'Подключать при включении':
      'Connect on boot',
  'Подключаться сразу после запуска':
      'Connect right after launch',
  'Подключение':
      'Connection',
  'Подключение…':
      'Connecting…',
  'Подключено':
      'Connected',
  'Подключить':
      'Connect',
  'Подключить Telegram':
      'Connect Telegram',
  'Подключить или отключить VPN из любой программы, даже когда Nexus свёрнут':
      'Connect or disconnect the VPN from any program, even when Nexus is minimized',
  'Подозрительный путь в архиве обновления':
      'Suspicious path in the update archive',
  'Подписка':
      'Subscription',
  'Подписка «{0}»':
      'Subscription “{0}”',
  'Подписка «{0}» добавлена: {1} серв.':
      'Subscription “{0}” added: {1} servers',
  'Подписка «{0}» закончилась — продлите её в боте':
      'Subscription “{0}” has expired — renew it in the bot',
  'Подписка «{0}» закончится завтра — продлите её в боте':
      'Subscription “{0}” ends tomorrow — renew it in the bot',
  'Подписка «{0}» закончится через 3 дня — продлите её в боте':
      'Subscription “{0}” ends in 3 days — renew it in the bot',
  'Подписка загружается без шифрования: её могут подменить или подсмотреть ключи. Попросите https-ссылку.':
      'The subscription is loaded without encryption: it can be tampered with or the keys spied on. Ask for an https link.',
  'Подписка заканчивается через {0} {1} — продлите её в боте':
      'Subscription ends in {0} {1} — renew it in the bot',
  'Подписка зашифрована для приложения Happ — попросите у поставщика обычную ссылку (для v2rayNG или Hiddify)':
      'The subscription is encrypted for the Happ app — ask your provider for a regular link (for v2rayNG or Hiddify)',
  'Подписка не найдена (404) — проверьте ссылку: возможно, она устарела, клиент удалён или срок истёк':
      'Subscription not found (404) — check the link: it may be outdated, the client deleted or expired',
  'Подписка с сайта {0} будет добавлена в Nexus.':
      'A subscription from {0} will be added to Nexus.',
  'Подписка слишком большая (больше 8 МБ)':
      'The subscription is too large (over 8 MB)',
  'Подписка указывает на адрес этого устройства — загрузка остановлена':
      'The subscription points to this device\'s own address — loading stopped',
  'Подписки':
      'Subscriptions',
  'Подписки, серверы и настройки под паролем. Восстановить — через «Добавить»':
      'Subscriptions, servers and settings under a password. Restore via “Add”',
  'Подпись релиза неверна — обновление отклонено':
      'Invalid release signature — update rejected',
  'Подтвердите прокси в окне Telegram':
      'Confirm the proxy in the Telegram window',
  'Подтвердите установку в системном окне':
      'Confirm the installation in the system dialog',
  'Поиск приложения':
      'Search apps',
  'Поиск сервера':
      'Search servers',
  'Пока VPN подключается или если он упал, iPhone не выходит в интернет напрямую. Локальная сеть остаётся доступной. Иногда мешает AirDrop и CarPlay. Применяется при следующем подключении':
      'While the VPN is connecting or if it drops, the iPhone doesn\'t go online directly. The local network stays available. May interfere with AirDrop and CarPlay. Applies on next connection',
  'Пока нет серверов':
      'No servers yet',
  'Получать пробные сборки раньше остальных. Если что-то сломается — «Откатить версию»':
      'Get test builds before everyone else. If something breaks — “Roll back version”',
  'Получите ссылку на подписку в Discord-боте NEXUS_VPN\nи вставьте её сюда':
      'Get a subscription link from the NEXUS_VPN Discord bot\nand paste it here',
  'Пользователь':
      'Basic',
  'Пользоваться прокси смогут только приложения, которым вы дали логин и пароль':
      'Only apps you gave the login and password to can use the proxy',
  'Порты {0}/{1} заняты другой программой (например, Happ или v2rayN) — Nexus использует {2}/{3}':
      'Ports {0}/{1} are used by another program (e.g. Happ or v2rayN) — Nexus uses {2}/{3}',
  'После добавления ключа или подписки':
      'After adding a key or subscription',
  'После перезагрузки телефона VPN поднимается сам, без открытия Nexus':
      'After the phone restarts, the VPN comes up by itself without opening Nexus',
  'Последние 14 дней':
      'Last 14 days',
  'Потяните список вниз, чтобы обновить все':
      'Pull the list down to refresh all',
  'Права администратора: ядро запускается из защищённой папки':
      'Administrator rights: the core runs from a protected folder',
  'Праздничное оформление до 30 ноября: закатное небо, неон и пальмы. Только в тёмной теме':
      'Special look until November 30: sunset sky, neon and palm trees. Dark theme only',
  'При запуске, подключении и переподключении VPN':
      'On launch, connect and reconnect',
  'Приложения без VPN':
      'Apps without VPN',
  'Про':
      'Pro',
  'Проверить':
      'Check',
  'Проверить ещё раз':
      'Check again',
  'Проверить задержку':
      'Test latency',
  'Проверить задержку группы':
      'Test group latency',
  'Проверить скорость всех серверов':
      'Test speed of all servers',
  'Проверка «{0}» ({1}): {2}{3}':
      'Check “{0}” ({1}): {2}{3}',
  'Проверка канала: «{0}» не ответил':
      'Connection check: “{0}” didn\'t respond',
  'Проверка связи':
      'Connection check',
  'Проверка: {0} из {1}':
      'Checking: {0} of {1}',
  'Проверка…':
      'Checking…',
  'Проверять обновления':
      'Check for updates',
  'Проверяю задержку…':
      'Testing latency…',
  'Проверяю…':
      'Checking…',
  'Программы':
      'Programs',
  'Продлить':
      'Renew',
  'Пропустить':
      'Skip',
  'Протокол':
      'Protocol',
  'Прошлая сессия: {0}':
      'Last session: {0}',
  'Пусто — вставьте ссылку':
      'Empty — paste a link',
  'Работа в фоне':
      'Background',
  'Работа в фоне разрешена':
      'Background work allowed',
  'Раз в сутки проверять и предлагать обновление':
      'Check daily and offer the update',
  'Раз в сутки проверять и ставить новую версию':
      'Check daily and install the new version',
  'Развернуть':
      'Maximize',
  'Разрешите Nexus устанавливать приложения и нажмите «Установить» ещё раз':
      'Allow Nexus to install apps and tap “Install” again',
  'Разрешить':
      'Allow',
  'Разрешить работу в фоне':
      'Allow background work',
  'Разрешить уведомления':
      'Allow notifications',
  'Режим TUN':
      'TUN mode',
  'Режим TUN доступен только в сборке Nexus из релиза':
      'TUN mode is only available in release builds of Nexus',
  'Режим TUN не перехватывает трафик: программы выходят в сеть с российским IP. Нажмите, чтобы переподключиться':
      'TUN mode isn\'t capturing traffic: apps reach the internet from a Russian IP. Tap to reconnect',
  'Режим TUN работает только с правами администратора — пока Nexus работает через системный прокси. Включите TUN в настройках ещё раз, чтобы перезапустить Nexus от администратора':
      'TUN mode needs administrator rights — for now Nexus uses the system proxy. Turn TUN on in settings again to restart Nexus as administrator',
  'Режим TUN создаёт виртуальную сетевую карту, и для этого Windows просит права администратора. Nexus перезапустится — подтвердите запрос Windows. Подписки и настройки сохранятся.':
      'TUN mode creates a virtual network adapter, so Windows asks for administrator rights. Nexus will restart — confirm the Windows prompt. Subscriptions and settings are kept.',
  'Режим TUN: весь трафик компьютера идёт через Nexus':
      'TUN mode: all computer traffic goes through Nexus',
  'Режим TUN: пока VPN работает, брандмауэр системы запрещает любой трафик мимо туннеля. Если ядро упадёт, интернет будет закрыт, пока вы не нажмёте «Отключить». Локальная сеть и DNS системы остаются доступны':
      'TUN mode: while the VPN is on, the system firewall blocks any traffic outside the tunnel. If the core crashes, the internet stays closed until you press “Disconnect”. The local network and system DNS remain available',
  'Режим VPN':
      'VPN mode',
  'Режим «Авто»':
      'Auto mode',
  'Режим «Авто» выключен — выбран «{0}»':
      'Auto mode off — “{0}” selected',
  'Режим «Авто»: трафик идёт, задержка {0} мс':
      'Auto mode: traffic flows, latency {0} ms',
  'Резервная копия':
      'Backup',
  'Результат проверки попадает в «Отчёт для поддержки».':
      'The result is included in the "Support report".',
  'Рекламные сети и трекеры не загружаются — страницы открываются быстрее, меньше трафика. Если сайт сломался, выключите блокировку':
      'Ad networks and trackers don\'t load — pages open faster and use less traffic. If a site breaks, turn blocking off',
  'Рекламные сети и трекеры не загружаются — страницы открываются быстрее, меньше трафика. Если сайт сломался, добавьте его в «Свои правила»':
      'Ad networks and trackers don\'t load — pages open faster and use less traffic. If a site breaks, add it to “Custom rules”',
  'Релиз не подписан — пропущен':
      'Release is not signed — skipped',
  'Релизы недоступны — репозиторий закрыт или пуст':
      'Releases unavailable — the repository is private or empty',
  'Российские приложения напрямую':
      'Russian apps direct',
  'Российские сайты напрямую':
      'Russian sites directly',
  'Российские сайты, IP и приложения (Госуслуги, банки, VK, Яндекс) работают напрямую, без VPN; остальное — через Nexus':
      'Russian sites, IPs and apps (Gosuslugi, banks, VK, Yandex) work directly without the VPN; everything else goes through Nexus',
  'Российские — напрямую':
      'Russian — direct',
  'С правами администратора используется ядро из сборки Nexus — оно обновляется вместе с приложением':
      'With administrator rights Nexus uses its bundled core — it updates together with the app',
  'С телефона':
      'From your phone',
  'Сайты видят ваш российский IP — трафик идёт мимо VPN. Нажмите, чтобы переподключиться':
      'Sites see your Russian IP — traffic is bypassing the VPN. Tap to reconnect',
  'Сайты видят российский IP — трафик идёт мимо VPN. Переподключитесь или выберите другой сервер.':
      'Websites see a Russian IP — traffic bypasses the VPN. Reconnect or pick another server.',
  'Сайты через VPN':
      'Sites via VPN',
  'Самый быстрый':
      'Fastest',
  'Самый быстрый из {0}{1}':
      'Fastest of {0}{1}',
  'Самый быстрый сервер и переподключение — сами':
      'Fastest server and reconnecting — automatic',
  'Сбросить':
      'Reset',
  'Сбросить всё':
      'Reset everything',
  'Сбросить всё?':
      'Reset everything?',
  'Сбросить статистику':
      'Reset statistics',
  'Сбросить статистику?':
      'Reset statistics?',
  'Свежий Xray приходит обновлением Nexus':
      'Fresh Xray arrives with Nexus updates',
  'Свернуть':
      'Minimize',
  'Светлая':
      'Light',
  'Свои правила':
      'Custom rules',
  'Сворачивать в трей':
      'Minimize to tray',
  'Связь пропала — переподключаюсь (попытка {0})…':
      'Connection lost — reconnecting (attempt {0})…',
  'Сегодня':
      'Today',
  'Сегодня: {0}':
      'Today: {0}',
  'Сейчас включён режим «Весь трафик»: российские приложения идут через VPN. Отмеченные вручную — всегда напрямую.':
      '“All traffic” mode is on: Russian apps go through the VPN. Apps you check manually always go direct.',
  'Сейчас установлена {0}. Выберите версию, которая работала хорошо.':
      '{0} is installed now. Choose a version that worked well.',
  'Сейчас: {0}':
      'Now: {0}',
  'Сервер':
      'Server',
  'Сервер «{0}»':
      'Server “{0}”',
  'Сервер не отвечает':
      'Server not responding',
  'Сервер не отвечает — выберите другой сервер или включите «Маскировку соединения» (Настройки → «Про»).':
      'The server doesn\'t respond — pick another server or turn on "Connection masking" (Settings → Pro).',
  'Сервер не отвечает — трафик не идёт. Выберите другой сервер':
      'The server isn\'t responding — no traffic is passing. Pick another server',
  'Сервер ответил кодом {0}':
      'Server responded with code {0}',
  'Сервер подписки':
      'Subscription server',
  'Сервер подписки не ответил вовремя':
      'The subscription server didn\'t respond in time',
  'Сервер подписки недоступен — проверьте интернет или подключитесь к VPN':
      'The subscription server is unreachable — check your internet or connect to the VPN',
  'Сервер подписки отвечает бесконечными перенаправлениями':
      'The subscription server keeps redirecting endlessly',
  'Сервер подписки перенаправил на незащищённый адрес — загрузка остановлена':
      'The subscription server redirected to an insecure address — loading stopped',
  'Сервер подписки прислал пустой ответ — возможно, подписка истекла или в ней нет серверов':
      'The subscription server sent an empty response — the subscription may have expired or has no servers',
  'Серверы':
      'Servers',
  'Сертификат сервера подписки недействителен или просрочен — сообщите владельцу подписки':
      'The subscription server certificate is invalid or expired — tell the subscription owner',
  'Сеть появилась — подключаюсь…':
      'Network is back — connecting…',
  'Сеть сменилась — переподключаюсь…':
      'Network changed — reconnecting…',
  'Система может остановить VPN':
      'The system may stop the VPN',
  'Системная связка ключей недоступна — подписки и ключи хранятся без шифрования (файл закрыт от других пользователей). Установите и разблокируйте GNOME Keyring или KWallet':
      'The system keyring is unavailable — subscriptions and keys are stored unencrypted (the file is closed to other users). Install and unlock GNOME Keyring or KWallet',
  'Системный DNS не удалось направить в туннель — подключаюсь без этого':
      'Couldn\'t route system DNS into the tunnel — connecting without it',
  'Системный прокси':
      'System proxy',
  'Сканер QR недоступен на этом устройстве':
      'QR scanner is not available on this device',
  'Сканер QR недоступен: {0}':
      'QR scanner unavailable: {0}',
  'Сканировать QR-код':
      'Scan QR code',
  'Скачанное ядро не запускается':
      'The downloaded core doesn\'t start',
  'Скачано и проверено — можно установить':
      'Downloaded and verified — ready to install',
  'Скопировано':
      'Copied',
  'Скопировано · буфер очистится через 2 мин':
      'Copied · clipboard clears in 2 min',
  'Скопировано подписок: {0}':
      'Subscriptions copied: {0}',
  'Скопировано: {0}':
      'Copied: {0}',
  'Скопировать':
      'Copy',
  'Скопировать ключ':
      'Copy key',
  'Скопировать подписки':
      'Copy subscriptions',
  'Скопировать ссылку':
      'Copy link',
  'Скопируйте ссылку из бота и нажмите сюда':
      'Copy the link from the bot and tap here',
  'Скорость':
      'Speed',
  'Скорость: {0} из {1}':
      'Speed: {0} of {1}',
  'Скрывать экран':
      'Hide screen',
  'Слишком большая копия':
      'The backup is too large',
  'Слишком много попыток. Подождите {0} с':
      'Too many attempts. Wait {0} s',
  'Слишком простой PIN-код':
      'PIN is too simple',
  'Сменить PIN-код':
      'Change PIN',
  'Сначала добавьте подписку или сервер':
      'Add a subscription or server first',
  'Сначала подключитесь':
      'Connect first',
  'Соединение прервалось':
      'The connection was interrupted',
  'Создать':
      'Create',
  'Сообщать о новой версии; скачивание — по кнопке «Установить»':
      'Notify about new versions; download with the “Install” button',
  'Сортировать по задержке':
      'Sort by latency',
  'Сохранено: через VPN {0}, напрямую {1}':
      'Saved: {0} via VPN, {1} direct',
  'Сохраните строку в заметках или отправьте себе. Чтобы восстановить: «Добавить» → вставить её → ввести пароль. Без пароля копию не открыть — его нельзя восстановить.':
      'Save the string in your notes or send it to yourself. To restore: “Add” → paste it → enter the password. Without the password the backup can\'t be opened — it can\'t be recovered.',
  'Сохранить':
      'Save',
  'Ссылка без шифрования: её могут подменить по дороге. Добавляйте, только если доверяете источнику.':
      'This link isn\'t encrypted: it could be tampered with on the way. Add it only if you trust the source.',
  'Ссылка на подписку (https://…) или ключ сервера (vless://, vmess://, trojan://, ss://)':
      'Subscription link (https://…) or server key (vless://, vmess://, trojan://, ss://)',
  'Ссылка подписки должна начинаться с https://':
      'A subscription link must start with https://',
  'Ссылка скопирована · буфер очистится через 2 мин':
      'Link copied · clipboard clears in 2 min',
  'Ссылка слишком длинная для QR-кода — скопируйте её':
      'The link is too long for a QR code — copy it',
  'Ссылку на подписку выдаёт бот NEXUS_VPN. Скопируйте её и нажмите кнопку — или отсканируйте QR-код.':
      'The NEXUS_VPN bot gives you a subscription link. Copy it and tap the button — or scan the QR code.',
  'Статистика трафика':
      'Traffic statistics',
  'Стереть всё':
      'Erase everything',
  'Считается только трафик через VPN, данные хранятся на этом устройстве. Оператор и провайдер могут считать иначе.':
      'Only VPN traffic is counted; the data is stored on this device. Your carrier or provider may count differently.',
  'ТБ':
      'TB',
  'Текст слишком длинный для QR-кода':
      'The text is too long for a QR code',
  'Текущий PIN-код':
      'Current PIN',
  'Телевизор в вашей сети: {0}':
      'TV on your network: {0}',
  'Телевизор не отвечает. На нём должно быть открыто окно «Добавить», а телефон — в той же сети Wi-Fi.':
      'The TV isn\'t responding. Keep the Add window open on it and make sure the phone is on the same Wi-Fi.',
  'Телевизор не подключён к домашней сети по Wi-Fi или кабелю — введите ссылку вручную.':
      'The TV isn\'t connected to a home network over Wi-Fi or cable — enter the link manually.',
  'Телевизор не принял ссылку. Откройте «Добавить» на телевизоре заново.':
      'The TV didn\'t accept the link. Open “Add” on the TV again.',
  'Телефон должен быть в той же сети Wi-Fi':
      'The phone must be on the same Wi-Fi network',
  'Тест скорости: {0} Мбит/с через «{1}»':
      'Speed test: {0} Mbps via “{1}”',
  'Только заблокированное':
      'Blocked only',
  'Только нужное':
      'Just the essentials',
  'Только прокси 127.0.0.1:10807 — им сможет пользоваться любое приложение на телефоне':
      'Proxy only 127.0.0.1:10807 — any app on the phone can use it',
  'Только рабочие':
      'Working only',
  'Тонкие настройки спрятаны и работают как настроены. Включите «Про», чтобы их увидеть':
      'Advanced settings are hidden and keep working as set. Switch to “Pro” to see them',
  'Транспорт':
      'Transport',
  'Трафик через «{0}» идёт, задержка {1} мс':
      'Traffic flows via “{0}”, latency {1} ms',
  'Тёмная':
      'Dark',
  'Убрать из избранного':
      'Remove from favorites',
  'Удалить':
      'Delete',
  'Удалить подписку?':
      'Delete subscription?',
  'Умный режим':
      'Smart mode',
  'Умный режим (РФ напрямую)':
      'Smart mode (Russia direct)',
  'Умный режим · российские сайты напрямую':
      'Smart mode · Russian sites direct',
  'Устанавливаю, Nexus перезапустится…':
      'Installing, Nexus will restart…',
  'Установить':
      'Install',
  'Установить и перезапустить':
      'Install and restart',
  'Установить обновление':
      'Install update',
  'Установка kill switch отменена':
      'Kill switch installation cancelled',
  'Установка ядра для TUN отменена':
      'Installing the core for TUN was cancelled',
  'Установлена последняя версия':
      'The latest version is installed',
  'Файл {0} изменён после установки — запуск с правами администратора отменён. Переустановите Nexus':
      'File {0} was changed after installation — running with administrator rights was cancelled. Reinstall Nexus',
  'Файл обновления изменился после проверки — установка отменена. Скачайте обновление ещё раз':
      'The update file changed after verification — installation cancelled. Download the update again',
  'Часть сайтов не открывается через этот сервер — попробуйте другой.':
      'Some sites don\'t open through this server — try another one.',
  'Через Nexus идут все программы: Telegram, игры, всё, что не смотрит на прокси':
      'All programs go through Nexus: Telegram, games, everything that ignores the proxy',
  'Через Nexus — YouTube, Instagram, Discord, Telegram, ИИ-сервисы и другие недоступные сайты; всё остальное — напрямую. Меньше нагрузки, банки и маркетплейсы не замечают VPN':
      'YouTube, Instagram, Discord, Telegram, AI services and other unavailable sites go through Nexus; everything else goes directly. Less load, banks and marketplaces don\'t notice the VPN',
  'Через VPN — только заблокированное':
      'Only blocked sites through the VPN',
  'Через VPN: {0} · напрямую: {1}':
      'Via VPN: {0} · direct: {1}',
  'Через «{0}» трафик не проходит — сервер не ответил':
      'No traffic through “{0}” — the server didn\'t respond',
  'Что нового':
      'What\'s new',
  'Что нового в {0}':
      'What\'s new in {0}',
  'Чтобы VPN не обрывался':
      'So the VPN doesn\'t drop',
  'Экономия батареи не мешает Nexus':
      'Battery saving doesn\'t interfere with Nexus',
  'Эта версия подписана другим ключом, и Android не поставит её поверх текущей. Скопируйте подписки (Откатить версию → Скопировать подписки), удалите Nexus и установите новую версию со страницы релиза. Дальше обновления пойдут как обычно.':
      'This version is signed with a different key, so Android won\'t install it over the current one. Copy your subscriptions (Roll back version → Copy subscriptions), uninstall Nexus and install the new version from the release page. Updates will work as usual after that.',
  'Эта сборка без источника обновлений':
      'This build has no update source',
  'Эти серверы уже добавлены':
      'These servers are already added',
  'Это зашифрованная ссылка Happ — её открывает только Happ. Попросите у сервиса обычную ссылку подписки':
      'This is an encrypted Happ link — only Happ can open it. Ask your service for a regular subscription link',
  'Это ключ доступа к серверу: с ним можно подключаться от вашего имени. Делитесь только с теми, кому доверяете.':
      'This is a server access key: anyone with it can connect as you. Share only with people you trust.',
  'Это не QR-код телевизора. На телевизоре откройте Nexus → «Добавить» и отсканируйте код с экрана.':
      'This isn\'t a TV QR code. On the TV, open Nexus → “Add” and scan the code on the screen.',
  'Это не резервная копия Nexus или она из новой версии':
      'This isn\'t a Nexus backup, or it\'s from a newer version',
  'Ядро':
      'Core',
  'Ядро Xray':
      'Xray core',
  'Ядро завершилось (код {0})':
      'Core exited (code {0})',
  'Ядро не запустилось.{0}':
      'The core didn\'t start.{0}',
  'Ядро не работает — интернет заблокирован (kill switch)':
      'The core is down — internet is blocked (kill switch)',
  'Ядро не работает — отключение':
      'The core is down — disconnecting',
  'Ядро обновлено до {0}':
      'Core updated to {0}',
  'Ядро обновляется вместе с приложением':
      'The core is updated together with the app',
  'Ядро перестало работать — перезапуск ({0} из 3)':
      'The core stopped — restarting ({0} of 3)',
  'август':
      'August',
  'апрель':
      'April',
  'выбрано: {0}':
      'selected: {0}',
  'декабрь':
      'December',
  'день':
      'day',
  'дней':
      'days',
  'дня':
      'days',
  'ещё {0} {1}':
      '{0} {1} left',
  'ещё не обновлялась':
      'not updated yet',
  'или вручную':
      'or manually',
  'или вставьте ссылку вручную':
      'or paste the link manually',
  'имена сайтов не находятся':
      'site names don\'t resolve',
  'июль':
      'July',
  'июнь':
      'June',
  'локации':
      'locations',
  'локаций':
      'locations',
  'локация':
      'location',
  'май':
      'May',
  'март':
      'March',
  'минут':
      'minutes',
  'минуту':
      'minute',
  'минуты':
      'minutes',
  'не найдено':
      'not found',
  'не отвечает':
      'not responding',
  'не открывается':
      'doesn\'t open',
  'не подключено':
      'not connected',
  'не удалось узнать':
      'couldn\'t find out',
  'нет связи':
      'no connection',
  'нет сервисов Google Play':
      'no Google Play services',
  'нет соединения — проверьте Wi-Fi или мобильные данные':
      'no connection — check Wi-Fi or mobile data',
  'ноябрь':
      'November',
  'октябрь':
      'October',
  'отключение…':
      'disconnecting…',
  'подключение…':
      'connecting…',
  'подключено':
      'connected',
  'подключитесь, чтобы проверить':
      'connect to check',
  'подписку':
      'subscription',
  'сентябрь':
      'September',
  'сервер':
      'server',
  'сервер не ответил за 6 с':
      'server didn\'t respond within 6 s',
  'сервера':
      'servers',
  'серверов':
      'servers',
  'скорость —':
      'speed —',
  'только что':
      'just now',
  'февраль':
      'February',
  'час':
      'hour',
  'часа':
      'hours',
  'часов':
      'hours',
  'ядро не запустилось':
      'core didn\'t start',
  'январь':
      'January',
  '— мс':
      '— ms',
  'Подписка «{0}» добавлена':
      'Subscription “{0}” added',
  'Подписка «{0}» добавлена · {1} {2}':
      'Subscription “{0}” added · {1} {2}',
  'Откройте Discord и отправьте боту команду /nexus с этим кодом, затем нажмите «Подключить»':
      'Open Discord, send the bot the /nexus command with this code, then tap “Connect”',
  'Откройте бота в Telegram, отправьте ему этот код и нажмите «Подключить»':
      'Open the bot in Telegram, send it this code and tap “Connect”',
  'Вход через {0}':
      'Sign in with {0}',
  'Попробовать снова':
      'Try again',
  'Загружаю подписку…':
      'Loading subscription…',
  'Получаю код…':
      'Getting a code…',
  'Код истёк — получите новый':
      'The code has expired — get a new one',
  'Новый код':
      'New code',
  'Код {0}':
      'Code {0}',
  'Ждём подтверждения в боте':
      'Waiting for confirmation in the bot',
  'Открыть {0}':
      'Open {0}',
  'Не удалось открыть — откройте {0} вручную':
      'Couldn\'t open — open {0} manually',
  'Команда скопирована — вставьте её в чат с ботом':
      'Command copied — paste it into the chat with the bot',
  'Скопировать команду':
      'Copy command',
  'Скопировать код':
      'Copy code',
  'Войти через {0}':
      'Sign in with {0}',
  'Ссылку Nexus сверяет с ботом: после перевыпуска она обновится сама':
      'Nexus checks the link with the bot: after it is reissued it updates by itself',
  'Аккаунт':
      'Account',
  'Устройство отключено от аккаунта · подписка осталась':
      'Device disconnected from the account · subscription kept',
  'Отключить от {0}':
      'Disconnect from {0}',
  'аккаунта':
      'account',
  'Устройство отключено в боте':
      'Device disconnected in the bot',
  'Бот прислал странный ответ':
      'The bot sent an unexpected response',
  'Слишком много попыток — подождите пару минут':
      'Too many attempts — wait a couple of minutes',
  'Бот сейчас недоступен — попробуйте позже':
      'The bot is unavailable right now — try later',
  'Бот не ответил — проверьте интернет':
      'The bot didn\'t respond — check your internet',
  'Не удалось связаться с ботом — проверьте интернет':
      'Couldn\'t reach the bot — check your internet',
  'Бот не выдал код — попробуйте позже':
      'The bot didn\'t issue a code — try later',
  '«{0}»: это устройство отключено от аккаунта {1}. Подписка осталась, но новую ссылку Nexus сам не получит — войдите заново':
      '“{0}”: this device was disconnected from the {1} account. The subscription stays, but Nexus won’t get a new link by itself — sign in again',
  'Название профиля':
      'Profile name',
  'Профили подключения':
      'Connection profiles',
  'Профиль запоминает режим маршрутизации, свои правила, DNS, блокировку рекламы, маскировку и выбор сервера. Сервер не меняется.':
      'A profile remembers the routing mode, your rules, DNS, ad blocking, obfuscation and server choice. The server does not change.',
  'выбран · настройки изменены':
      'selected · settings changed',
  'Записать текущие настройки':
      'Save current settings',
  'Сохранить текущие настройки как профиль':
      'Save current settings as a profile',
  'Шаблоны':
      'Templates',
  'весь трафик':
      'all traffic',
  'только заблокированное':
      'blocked only',
  'умный режим':
      'smart mode',
  'без рекламы':
      'no ads',
  'маскировка':
      'obfuscation',
  'правил: {0}':
      'rules: {0}',
  'Профиль выбора: {0}':
      'Pick profile: {0}',
  'Справа — оценка составляющей и её вес в профиле. История хранится только на этом устройстве, 30 дней.':
      'On the right: each component\'s score and its weight in the profile. History is kept only on this device for 30 days.',
  'Стереть данные синхронизации?':
      'Erase sync data?',
  'Зашифрованная копия настроек будет удалена у бота. На этом и других устройствах всё останется как есть.':
      'The encrypted copy of your settings will be deleted from the bot. Everything stays as is on this and other devices.',
  'Стереть':
      'Erase',
  'Синхронизация между устройствами':
      'Sync between devices',
  'Подписки, избранное, свои правила, профили, названия серверов и оформление. Данные шифруются на устройстве паролем синхронизации — бот хранит только шифротекст и прочитать его не может. Ключи серверов, PIN-код и токены устройств не передаются.':
      'Subscriptions, favorites, your rules, profiles, server names and appearance. Data is encrypted on the device with your sync password: the bot stores only ciphertext and cannot read it. Server keys, PIN and device tokens are not sent.',
  'Сначала войдите через Discord или Telegram (кнопка на экране добавления подписки) — синхронизация идёт через бота.':
      'First sign in with Discord or Telegram (button on the add subscription screen): sync goes through the bot.',
  'Пароль синхронизации':
      'Sync password',
  'Одинаковый на всех устройствах. Забудете — данные у бота не восстановить, только стереть.':
      'The same on all devices. If you forget it, the data on the bot cannot be recovered, only erased.',
  'Включить синхронизацию':
      'Turn on sync',
  'Включена':
      'On',
  'Синхронизировать сейчас':
      'Sync now',
  'Выключить на этом устройстве':
      'Turn off on this device',
  'Выключить и стереть у бота':
      'Turn off and erase from the bot',
  'Есть утечка мимо VPN — включите kill switch (Настройки → «Про») и переподключитесь.':
      'There is a leak outside the VPN: turn on the kill switch (Settings → "Pro") and reconnect.',
  'Канал теряет пакеты — сайты будут подтормаживать. Попробуйте другой сервер или включите «Маскировку соединения».':
      'The link is losing packets, so sites will lag. Try another server or turn on "Connection obfuscation".',
  'Проверить утечки DNS и IPv6':
      'Check DNS and IPv6 leaks',
  'Результат проверки попадает в «Отчёт для поддержки». Проверка утечек обращается к сервису bash.ws.':
      'The result goes into the "Support report". The leak check contacts the bash.ws service.',
  'Новое правило':
      'New rule',
  'Правило':
      'Rule',
  'Что проверять':
      'What to match',
  'Значение':
      'Value',
  'Названия категорий — как в базах geosite/geoip: ru, cn, category-ads-all, google, telegram…':
      'Category names as in the geosite/geoip databases: ru, cn, category-ads-all, google, telegram…',
  'Не похоже на {0}':
      'Doesn\'t look like {0}',
  'Импорт правил':
      'Import rules',
  'Вставьте правила Nexus (JSON), правила Clash («DOMAIN-SUFFIX,site.com,DIRECT»), маршрутизацию v2rayN или просто список сайтов и IP.':
      'Paste Nexus rules (JSON), Clash rules ("DOMAIN-SUFFIX,site.com,DIRECT"), v2rayN routing or just a list of sites and IPs.',
  'Для простого списка:':
      'For a plain list:',
  'Правил не найдено':
      'No rules found',
  'Добавлено правил: {0}':
      'Rules added: {0}',
  'Импорт':
      'Import',
  'Экспорт':
      'Export',
  'Правила скопированы':
      'Rules copied',
  'Правила проверяются сверху вниз: срабатывает первое подходящее. Перетащите, чтобы изменить порядок. Свои правила важнее режима маршрутизации.':
      'Rules are checked top to bottom: the first match wins. Drag to reorder. Your rules take priority over the routing mode.',
  'Правил пока нет — добавьте первое кнопкой «Правило»':
      'No rules yet. Add the first one with the "Rule" button',
  'Куда пойдёт адрес?':
      'Where will an address go?',
  'youtube.com или 8.8.8.8':
      'youtube.com or 8.8.8.8',
  'Сервер: {0}':
      'Server: {0}',
  'Сейчас лучший в «Авто»: {0}':
      'Current best in "Auto": {0}',
  'Адреса: {0}':
      'Addresses: {0}',
  'DNS: имя сайта ищет ядро через зашифрованный DNS (DoH), а соединение идёт напрямую':
      'DNS: the core resolves the site name over encrypted DNS (DoH), and the connection goes direct',
  'DNS: зашифрованный (DoH) через VPN':
      'DNS: encrypted (DoH) through the VPN',
  'Профиль: не выбран':
      'Profile: none',
  'Профиль: {0}{1}':
      'Profile: {0}{1}',
  'Лучший сервер':
      'Best server',
  'Ни один сервер не ответил':
      'No server responded',
  'Выбран: {0} · оценка {1}':
      'Selected: {0} · score {1}',
  'Почему?':
      'Why?',
  'Оценка':
      'Score',
  '{0} из 100 · почему':
      '{0} of 100 · why',
  'Оценка сервера':
      'Server score',
  'нет данных':
      'no data',
  'к прошлому':
      'vs previous',
  'Сравнение':
      'Comparison',
  'Эта неделя':
      'This week',
  'Этот месяц (по {0}-е)':
      'This month (to day {0})',
  'История подключений':
      'Connection history',
  'Пока пусто — сессии появятся после первого подключения':
      'Empty for now: sessions will appear after the first connection',
  'Серверы за 30 дней':
      'Servers in 30 days',
  'Почему заканчивались сессии':
      'Why sessions ended',
  '{0} мс в среднем':
      '{0} ms on average',
  'Игры, видео, работа, приватность — набор настроек в одно касание':
      'Gaming, video, work, privacy: a set of settings in one tap',
  'Сейчас: {0}{1}':
      'Now: {0}{1}',
  ' (изменён)':
      ' (modified)',
  'Сайты, IP, страны и программы — через VPN, напрямую или блок. Проверка «куда пойдёт адрес»':
      'Sites, IPs, countries and apps: through VPN, direct or blocked. "Where will an address go" check',
  'Правил: {0} · проверка «куда пойдёт адрес»':
      'Rules: {0} · "where will an address go" check',
  'Выбор лучшего сервера':
      'Best server choice',
  'Подписки, правила и профили на всех устройствах. Шифруется на устройстве':
      'Subscriptions, rules and profiles on all devices. Encrypted on the device',
  'Сайт и поддомены':
      'Site and subdomains',
  'Точный адрес сайта':
      'Exact site address',
  'Слово в адресе':
      'Word in address',
  'IP или подсеть':
      'IP or subnet',
  'Страна (по IP)':
      'Country (by IP)',
  'Категория сайтов':
      'Site category',
  'Программа':
      'App',
  'через VPN':
      'through VPN',
  'напрямую':
      'direct',
  'блокировать':
      'block',
  'Лишнее: правило {0} уже делает то же самое':
      'Redundant: rule {0} already does the same',
  'Не сработает: его перекрывает правило {0} ({1})':
      'Won\'t fire: it is overridden by rule {0} ({1})',
  'Отключили вы':
      'You disconnected',
  'Сервер перестал отвечать':
      'The server stopped responding',
  'Пропала или сменилась сеть':
      'The network was lost or changed',
  'Соединение оборвалось (ядро или система)':
      'The connection dropped (core or system)',
  'Смена сервера':
      'Server switch',
  'VPN забрало другое приложение':
      'Another app took over the VPN',
  'Бот не поддерживает синхронизацию — обновите бота':
      'The bot does not support sync: update the bot',
  'Синхронизация недоступна (код {0})':
      'Sync is unavailable (code {0})',
  'Слишком много данных для синхронизации':
      'Too much data to sync',
  'Локальная сеть и служебные адреса — всегда напрямую':
      'Local network and service addresses: always direct',
  'Блокировка рекламы':
      'Ad blocking',
  'Сервисы, замедленные или заблокированные в России (YouTube, Instagram, Discord…) — всегда через VPN':
      'Services throttled or blocked in Russia (YouTube, Instagram, Discord…): always through VPN',
  'Российские сайты (.ru, .рф, VK, Яндекс, Госуслуги) — напрямую':
      'Russian sites (.ru, .рф, VK, Yandex, Gosuslugi): direct',
  'Российские IP-адреса — напрямую':
      'Russian IP addresses: direct',
  'Список заблокированных в России сайтов — через VPN':
      'List of sites blocked in Russia: through VPN',
  'Telegram и DNS — через VPN':
      'Telegram and DNS: through VPN',
  'Всё остальное в режиме «Только заблокированное» — напрямую':
      'Everything else in "Blocked only" mode: direct',
  'Программы «напрямую»':
      '"Direct" apps',
  'Программы «через VPN»':
      '"Through VPN" apps',
  'DNS-запросы — во встроенный DNS ядра':
      'DNS queries: to the core\'s built-in DNS',
  'Всё остальное — через «Авто»':
      'Everything else: through "Auto"',
  'Ваше правило':
      'Your rule',
  'Правило без названия':
      'Unnamed rule',
  'Адрес домена не найден — правила по IP не проверялись':
      'Domain address not found: IP rules were not checked',
  'Режим прокси: правила по IP срабатывают, только если ни одно правило по сайту не подошло':
      'Proxy mode: IP rules apply only if no site rule matched',
  'Правила для программ здесь не учитываются — они зависят от того, какая программа подключается':
      'App rules are not considered here: they depend on which app connects',
  'Ни одно правило не подошло — по умолчанию {0}':
      'No rule matched: by default {0}',
  'через «Авто» (лучший сервер пула)':
      'through "Auto" (best server of the pool)',
  'напрямую, мимо VPN':
      'direct, bypassing the VPN',
  'заблокировано':
      'blocked',
  'во встроенный DNS':
      'to the built-in DNS',
  'Качество канала':
      'Link quality',
  'ни один запрос не прошёл':
      'no request succeeded',
  'потери {0}% · медиана {1} мс · джиттер {2} мс':
      'loss {0}% · median {1} ms · jitter {2} ms',
  'правила брандмауэра установлены: трафик мимо туннеля запрещён':
      'firewall rules installed: traffic outside the tunnel is blocked',
  'выключен — при обрыве VPN трафик пойдёт напрямую':
      'off: if the VPN drops, traffic will go direct',
  'Утечка DNS':
      'DNS leak',
  'Nexus на Android сам работает мимо VPN, поэтому DNS других приложений изнутри не проверить. Откройте dnsleaktest.com в браузере при включённом VPN':
      'On Android Nexus itself works outside the VPN, so other apps\' DNS cannot be checked from inside. Open dnsleaktest.com in a browser with the VPN on',
  'Режим прокси: программы без поддержки прокси спрашивают DNS у провайдера — так устроен этот режим. Полная защита — в режиме TUN':
      'Proxy mode: apps without proxy support ask your provider for DNS; that is how this mode works. Full protection is in TUN mode',
  'сервис проверки (bash.ws) недоступен':
      'the check service (bash.ws) is unavailable',
  'DNS-запросы видит провайдер: {0}':
      'Your provider sees DNS queries: {0}',
  'DNS через VPN: {0}':
      'DNS through VPN: {0}',
  'Утечка IPv6':
      'IPv6 leak',
  'IPv6 мимо VPN не выходит':
      'IPv6 does not go outside the VPN',
  'сайты доступны по IPv6 мимо VPN ({0}) — включите kill switch':
      'sites are reachable over IPv6 outside the VPN ({0}): turn on the kill switch',
  'Порт ядра занят другой программой. Закройте другой VPN или прокси-клиент и подключитесь снова':
      'The core port is taken by another program. Close the other VPN or proxy client and connect again',
  'Повреждены базы маршрутизации (geoip/geosite). Переустановите Nexus или обновите ядро в настройках':
      'Routing databases (geoip/geosite) are damaged. Reinstall Nexus or update the core in settings',
  'Ядро не приняло настройки сервера: ссылка неполная или формат не поддерживается этой версией ядра. Обновите подписку':
      'The core did not accept the server settings: the link is incomplete or the format is not supported by this core version. Update the subscription',
  'Сервер отверг ключ Reality: ключ в подписке устарел. Обновите подписку':
      'The server rejected the Reality key: the key in the subscription is outdated. Update the subscription',
  'Сертификат сервера не прошёл проверку: неверное имя сайта (SNI) или сертификат истёк. Обновите подписку или напишите владельцу сервера':
      'The server certificate failed verification: wrong site name (SNI) or the certificate expired. Update the subscription or contact the server owner',
  'Сервер отказал в соединении: он выключен или порт закрыт. Выберите другой сервер':
      'The server refused the connection: it is off or the port is closed. Choose another server',
  'Сервер не отвечает вовремя: он перегружен или соединение блокируется. Включите «Маскировку соединения» или выберите другой сервер':
      'The server does not respond in time: it is overloaded or the connection is blocked. Turn on "Connection obfuscation" or choose another server',
  'Не удалось найти адрес сервера (DNS). Проверьте интернет или выберите сервер с IP-адресом':
      'Could not find the server address (DNS). Check the internet or choose a server with an IP address',
  'Нет пути к серверу: пропал интернет или сеть не пускает к этому адресу':
      'No route to the server: the internet is down or the network blocks this address',
  'Соединение оборвал сервер или кто-то по пути. Если повторяется — включите «Маскировку соединения» или смените сервер':
      'The connection was cut by the server or something along the way. If it repeats, turn on "Connection obfuscation" or change the server',
  'Сервер не узнал ваш ключ: подписка истекла или ключ удалён. Обновите подписку или продлите её':
      'The server did not recognize your key: the subscription expired or the key was removed. Update or renew the subscription',
  'Не хватает прав: для режима TUN Nexus нужно запустить от администратора':
      'Insufficient permissions: TUN mode requires running Nexus as administrator',
  'Не удалось создать виртуальную сетевую карту (TUN). Перезапустите Nexus от администратора или выключите TUN':
      'Could not create the virtual network adapter (TUN). Restart Nexus as administrator or turn off TUN',
  'Игры':
      'Gaming',
  'Видео':
      'Video',
  'Работа':
      'Work',
  'Приватность':
      'Privacy',
  'Сбалансированный':
      'Balanced',
  'Видео и загрузки':
      'Video and downloads',
  'Стабильность':
      'Stability',
  'Только избранные':
      'Favorites only',
  'Задержка, потери и стабильность поровну':
      'Latency, loss and stability equally',
  'Минимальная задержка и ровный пинг':
      'Minimal latency and steady ping',
  'Скорость и стабильность важнее задержки':
      'Speed and stability matter more than latency',
  'Меньше обрывов и потерь, даже ценой скорости':
      'Fewer drops and losses, even at the cost of speed',
  'Выбор только среди серверов из «Избранного»':
      'Choose only among servers in "Favorites"',
  'задержка — медиана {0} мс по {1} замерам':
      'latency: median {0} ms over {1} measurements',
  'задержка не измерялась':
      'latency not measured',
  'ответил на {0} из {1} проверок':
      'responded to {0} of {1} checks',
  'разброс задержки ≈{0} мс':
      'latency spread ≈{0} ms',
  'подключений: {0} удачных, {1} неудачных, обрывов {2}':
      'connections: {0} successful, {1} failed, {2} drops',
  'подключений ещё не было — стабильность средняя':
      'no connections yet: average stability',
  'скорость {0} Мбит/с (последняя проверка)':
      'speed {0} Mbit/s (last test)',
  'скорость не проверялась — средняя оценка':
      'speed not tested: average score',
  'Потери':
      'Loss',
  'Ровность':
      'Steadiness',
  'не ответил на последнюю проверку':
      'did not respond to the last check',
  'Сначала войдите через Discord или Telegram — синхронизация идёт через бота':
      'First sign in with Discord or Telegram: sync goes through the bot',
  'Пароль не подходит к данным, уже сохранённым другим устройством':
      'The password does not match data already saved by another device',
  'Пароль синхронизации не подходит к данным у бота — введите его заново':
      'The sync password does not match the data on the bot: enter it again',
  'Синхронизировано {0}':
      'Synced {0}',
  'Устройство отключено в боте — синхронизация остановлена':
      'Device unlinked in the bot: sync stopped',
  'Профиль':
      'Profile',
  'Подключение отменено — останавливаю ядро':
      'Connection cancelled: stopping the core',
  'Защищён только IPv4: IPv6 и DNS системы идут мимо VPN. Включите kill switch в настройках — он закроет этот путь':
      'Only IPv4 is protected: IPv6 and system DNS go outside the VPN. Turn on the kill switch in settings to close this path',
  'Режим прокси: защищены браузеры и программы, которые используют системный прокси. Игры и часть приложений идут мимо VPN — для них включите TUN':
      'Proxy mode: browsers and apps that use the system proxy are protected. Games and some apps bypass the VPN; turn on TUN for them',
  'Компонент NaiveProxy отсутствует. Установите полный пакет Nexus':
      'NaiveProxy is missing. Install the complete Nexus package',
  'Некорректная ссылка NaiveProxy': 'Invalid NaiveProxy link',
  'Не удалось выделить порт для NaiveProxy':
      'Could not reserve a port for NaiveProxy',
  'Не удалось запустить NaiveProxy': 'Could not start NaiveProxy',
  'NaiveProxy доступен на компьютере в режиме системного прокси':
      'NaiveProxy is available in desktop system proxy mode',
  'Для NaiveProxy выключите режим TUN': 'Turn off TUN mode to use NaiveProxy',
  'Для NaiveProxy запустите Nexus без прав администратора':
      'Run Nexus without administrator privileges to use NaiveProxy',
};
