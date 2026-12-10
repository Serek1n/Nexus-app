import '../l10n.dart';

/// Понятное объяснение строки журнала Xray: что случилось и что делать.
/// null — строка неизвестная: её показывают как есть (неверная подсказка
/// хуже никакой, поэтому здесь только проверенные шаблоны).
String? explainXray(String line) {
  final l = line.toLowerCase();
  for (final (pattern, text) in _rules) {
    if (pattern.hasMatch(l)) return text();
  }
  return null;
}

/// Объяснение для последних строк журнала (первая узнанная, с конца).
String? explainXrayTail(Iterable<String> lines) {
  for (final l in lines.toList().reversed) {
    final e = explainXray(l);
    if (e != null) return e;
  }
  return null;
}

final List<(RegExp, String Function())> _rules = [
  (RegExp(r'address already in use|bind: only one usage|failed to listen'),
      () => tr('Порт ядра занят другой программой. Закройте другой VPN или прокси-клиент и подключитесь снова')),
  (RegExp(r'failed to load geo|geosite|geoip.*(not found|failed)|code not found in'),
      () => tr('Повреждены базы маршрутизации (geoip/geosite). Переустановите Nexus или обновите ядро в настройках')),
  (RegExp(r'invalid config|failed to parse|unknown (protocol|transport)|json: (cannot|unknown)'),
      () => tr('Ядро не приняло настройки сервера: ссылка неполная или формат не поддерживается этой версией ядра. Обновите подписку')),
  (RegExp(r'reality: processed invalid connection|reality.*(invalid|verify)'),
      () => tr('Сервер отверг ключ Reality: ключ в подписке устарел. Обновите подписку')),
  (RegExp(r'x509|certificate (signed by unknown|is valid for|has expired)|tls: (failed to verify|bad certificate)'),
      () => tr('Сертификат сервера не прошёл проверку: неверное имя сайта (SNI) или сертификат истёк. Обновите подписку или напишите владельцу сервера')),
  (RegExp(r'connection refused|actively refused'),
      () => tr('Сервер отказал в соединении: он выключен или порт закрыт. Выберите другой сервер')),
  (RegExp(r'i/o timeout|context deadline exceeded|connection timed out|handshake timeout'),
      () => tr('Сервер не отвечает вовремя: он перегружен или соединение блокируется. Включите «Маскировку соединения» или выберите другой сервер')),
  (RegExp(r'no such host|lookup .* (no such host|server misbehaving)|dns.*(failed|no answer)'),
      () => tr('Не удалось найти адрес сервера (DNS). Проверьте интернет или выберите сервер с IP-адресом')),
  (RegExp(r'network is unreachable|no route to host'),
      () => tr('Нет пути к серверу: пропал интернет или сеть не пускает к этому адресу')),
  (RegExp(r'connection reset by peer|forcibly closed|\beof\b'),
      () => tr('Соединение оборвал сервер или кто-то по пути. Если повторяется — включите «Маскировку соединения» или смените сервер')),
  (RegExp(r'invalid user|user not found|invalid request user id|authentication failed'),
      () => tr('Сервер не узнал ваш ключ: подписка истекла или ключ удалён. Обновите подписку или продлите её')),
  (RegExp(r'operation not permitted|permission denied|access is denied'),
      () => tr('Не хватает прав: для режима TUN Nexus нужно запустить от администратора')),
  (RegExp(r'wintun|tun device|create tun'),
      () => tr('Не удалось создать виртуальную сетевую карту (TUN). Перезапустите Nexus от администратора или выключите TUN')),
];
