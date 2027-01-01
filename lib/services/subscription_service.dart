import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models.dart';
import 'config_builder.dart';
import 'formats.dart';
import 'naive_profile.dart';
import '../l10n.dart';

const supportedSchemes = [
  'vless',
  'vmess',
  'trojan',
  'ss',
  'socks',
  'hysteria2',
  'hy2',
  'wireguard',
  'wg',
  ...naiveSchemes,
];

String newId() {
  final r = Random.secure();
  return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      List.generate(4, (_) => r.nextInt(36).toRadixString(36)).join();
}

bool isShareLink(String s) {
  final i = s.indexOf('://');
  if (i <= 0) return false;
  return supportedSchemes.contains(s.substring(0, i).toLowerCase());
}

bool isHttpUrl(String s) =>
    s.startsWith('http://') || s.startsWith('https://');

/// Пытается декодировать base64 (обычный и url-safe, с/без паддинга).
String? tryBase64(String s) {
  var t = s.replaceAll(RegExp(r'\s'), '');
  if (t.isEmpty) return null;
  t = t.replaceAll('-', '+').replaceAll('_', '/');
  while (t.length % 4 != 0) {
    t += '=';
  }
  try {
    return utf8.decode(base64.decode(t), allowMalformed: true);
  } catch (_) {
    return null;
  }
}

/// Достаёт все поддерживаемые ссылки из произвольного текста
/// (тело подписки в base64 или обычным списком, вставка из буфера).
List<String> extractLinks(String raw) {
  var text = raw.trim();
  // sing-box (JSON) и Clash / Mihomo (YAML) — переводим в обычные ссылки.
  final converted = convertSubscription(text);
  if (converted.isNotEmpty) return converted.toSet().toList();
  if (!text.contains('://')) {
    final decoded = tryBase64(text);
    if (decoded != null && decoded.contains('://')) text = decoded;
  }
  // Повторы (одна ссылка дважды) убираем, порядок сохраняем.
  // Строка-ссылка берётся целиком: в названии сервера после «#» бывают
  // пробелы. Обычный текст со ссылками внутри режется по пробелам.
  final out = <String>{};
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (isShareLink(line) && line.contains('#')) {
      final cut = line.indexOf('#');
      // До «#» пробелов быть не может — иначе это несколько ссылок в строке.
      if (!line.substring(0, cut).contains(RegExp(r'\s')) &&
          !line.substring(cut).contains('://')) {
        out.add(line);
        continue;
      }
    }
    out.addAll(line.split(RegExp(r'\s+')).where(isShareLink));
  }
  return out.toList();
}

/// Превращает ссылку в профиль. Возвращает null, если ссылку не удалось разобрать.
ServerProfile? profileFromLink(String link, {String? subscriptionId}) {
  if (isNaiveLink(link)) {
    final parsed = parseNaiveLink(link);
    if (parsed == null) return null;
    return ServerProfile(
      id: newId(),
      link: link,
      name: parsed.name,
      protocol: 'NaiveProxy',
      host: parsed.endpoint.host,
      port: parsed.endpoint.hasPort ? parsed.endpoint.port : 443,
      subscriptionId: subscriptionId,
    );
  }
  if (isWireguardLink(link)) {
    if (wireguardOutbound(link) == null) return null;
    final u = Uri.tryParse(link.trim().replaceFirst(
        RegExp(r'^wg://', caseSensitive: false), 'wireguard://'));
    if (u == null) return null;
    final frag = Uri.decodeComponent(u.fragment).trim();
    return ServerProfile(
      id: newId(),
      link: link,
      name: frag.isEmpty ? '${u.host}:${u.hasPort ? u.port : 51820}' : frag,
      protocol: 'WireGuard',
      host: u.host,
      port: u.hasPort ? u.port : 51820,
      subscriptionId: subscriptionId,
    );
  }
  try {
    final parsed = V2ray.parseFromURL(link);
    // Проверяем, что конфиг вообще собирается.
    final built = parsed.getFullConfiguration();
    // Транспорты, которые ядро Xray больше не поддерживает: с таким
    // сервером оно не запустится (а в режиме «Авто» — со всеми сразу).
    try {
      final ob = ((jsonDecode(built) as Map)['outbounds'] as List).first as Map;
      final net = '${(ob['streamSettings'] as Map?)?['network'] ?? ''}';
      if (const {'h2', 'http', 'quic'}.contains(net)) {
        throw FormatException('unsupported transport $net');
      }
    } on FormatException {
      rethrow;
    } catch (_) {}
    final scheme = link.substring(0, link.indexOf('://')).toLowerCase();
    var name = parsed.remark.trim();
    if (name.isEmpty) name = '${parsed.address}:${parsed.port}';
    return ServerProfile(
      id: newId(),
      link: link,
      name: name,
      protocol: switch (scheme) {
        'ss' => 'Shadowsocks',
        'vless' => 'VLESS',
        'vmess' => 'VMess',
        'trojan' => 'Trojan',
        'socks' => 'SOCKS',
        _ => 'Hysteria2',
      },
      host: parsed.address,
      port: parsed.port,
      subscriptionId: subscriptionId,
    );
  } catch (_) {
    return null;
  }
}

class FetchResult {
  FetchResult(this.servers, this.meta);
  final List<ServerProfile> servers;
  final Subscription meta;
}

/// Ошибка сети, а не ответ сервера: провайдер оборвал соединение,
/// не прошло TLS-рукопожатие, истекло время. Такие подписки пробуем
/// загрузить через туннель Nexus.
bool isTransportError(Object e) =>
    e is IOException || e is TimeoutException || e is http.ClientException;

/// Понятный текст для сетевой ошибки.
String transportErrorText(Object e) {
  if ('$e'.contains('CERTIFICATE_VERIFY_FAILED')) {
    return tr('Сертификат сервера подписки недействителен или просрочен — сообщите владельцу подписки');
  }
  if (e is HandshakeException || e is TlsException ||
      '$e'.contains('Handshake')) {
    return tr('Не удалось установить защищённое соединение с сервером подписки — похоже, адрес блокирует провайдер. Подключитесь к VPN и повторите');
  }
  if (e is TimeoutException) return tr('Сервер подписки не ответил вовремя');
  return tr('Сервер подписки недоступен — проверьте интернет или подключитесь к VPN');
}

bool _isLoopback(String host) {
  final h = host.toLowerCase().replaceAll('[', '').replaceAll(']', '');
  return h == 'localhost' ||
      h.endsWith('.localhost') ||
      h.startsWith('127.') ||
      h == '0.0.0.0' ||
      h == '::1' ||
      h == '::';
}

/// Что вышло из разбора тела подписки.
class _Parsed {
  const _Parsed(this.servers, [this.why]);
  final List<ServerProfile> servers;

  /// Понятная причина, если серверов нет.
  final String? why;
}

/// Протоколы, которые бывают в подписках, но ядро Xray их не знает.
const _foreignSchemes = {
  'tuic': 'TUIC',
  'hysteria': 'Hysteria 1',
  'hy': 'Hysteria 1',
  'anytls': 'AnyTLS',
  'ssr': 'ShadowsocksR',
  'juicity': 'Juicity',
  'mieru': 'Mieru',
  'ssh': 'SSH',
};

/// Текст подписки → серверы. Чистая функция: годится для [Isolate.run].
_Parsed _parseBody(List<int> bytes, String subId) {
  var body = utf8.decode(bytes, allowMalformed: true).trim();
  if (body.startsWith('\uFEFF')) body = body.substring(1);
  final links = extractLinks(body);
  final servers = <ServerProfile>[];
  for (final l in links.take(1000)) {
    final p = profileFromLink(l, subscriptionId: subId);
    // Сервер из подписки не может указывать на сам компьютер/телефон:
    // так чужая подписка могла бы стучаться в локальные службы устройства.
    if (p != null && !_isLoopback(p.host)) servers.add(p);
  }
  if (servers.isNotEmpty) return _Parsed(servers);
  if (links.isNotEmpty) {
    return _Parsed(
        servers, tr('Не удалось разобрать ссылки из подписки'));
  }
  // Почему пусто — чтобы человек знал, что делать дальше.
  final low = body.toLowerCase();
  if (body.isEmpty) {
    return _Parsed(servers,
        tr('Сервер подписки прислал пустой ответ — возможно, подписка истекла или в ней нет серверов'));
  }
  if (low.contains('happ://crypt')) {
    return _Parsed(servers,
        tr('Подписка зашифрована для приложения Happ — попросите у поставщика обычную ссылку (для v2rayNG или Hiddify)'));
  }
  if (low.startsWith('<!doctype') || low.startsWith('<html') ||
      low.startsWith('<')) {
    return _Parsed(servers,
        tr('Вместо списка серверов пришла веб-страница — проверьте, что это ссылка на подписку, а не на сайт'));
  }
  var text = body;
  if (!text.contains('://')) text = tryBase64(text) ?? text;
  final found = <String>{};
  for (final m in RegExp(r'([a-z][a-z0-9+.-]{1,15})://', caseSensitive: false)
      .allMatches(text)) {
    final name = _foreignSchemes[m.group(1)!.toLowerCase()];
    if (name != null) found.add(name);
  }
  if (found.isNotEmpty) {
    return _Parsed(servers,
        tr('В подписке только серверы {0} — ядро Xray их не поддерживает', [found.join(', ')]));
  }
  return _Parsed(servers, tr('В подписке не найдено ни одного сервера'));
}

class SubscriptionService {
  /// Случайный идентификатор этой установки (задаёт AppState при запуске).
  static String? deviceId;

  /// Версия Nexus для User-Agent (задаёт AppState). Начало «v2rayNG» —
  /// чтобы панели отдавали обычный список ссылок.
  static String appVersion = '';
  static String get userAgent =>
      'v2rayNG/1.10.0 Nexus/${appVersion.isEmpty ? '2' : appVersion}';

  /// Разбор заголовка subscription-userinfo:
  /// «upload=..; download=..; total=..; expire=..». Числа бывают дробными.
  static void applyUserInfo(Subscription sub, String? info) {
    if (info == null) return;
    for (final part in info.split(';')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      final n = num.tryParse(kv[1].trim());
      final v = n == null || n.isNaN || n.isInfinite || n < 0 ? 0 : n.toInt();
      switch (kv[0].trim().toLowerCase()) {
        case 'upload':
          sub.upload = v;
        case 'download':
          sub.download = v;
        case 'total':
          sub.total = v;
        case 'expire':
          // Секунды; 0 — бессрочно. Явный мусор (до 2001 или после 2200
          // года) тоже считаем «бессрочно».
          sub.expire = v > 1000000000 && v < 7258118400
              ? DateTime.fromMillisecondsSinceEpoch(v * 1000)
              : null;
      }
    }
  }

  /// profile-update-interval: часы, от 1 до 168; иначе null.
  static int? updateHours(String? v) {
    final h = int.tryParse(v?.trim() ?? '');
    return h == null || h < 1 || h > 168 ? null : h;
  }

  static String? _decodeHeader(String? v) {
    if (v == null || v.isEmpty) return null;
    if (v.startsWith('base64:')) {
      return tryBase64(v.substring(7))?.trim();
    }
    return v.trim();
  }

  /// Только http(s)-ссылки разумной длины.
  static String? _safeUrl(String? v) {
    if (v == null || v.length > 500) return null;
    final u = Uri.tryParse(v);
    return u != null && (u.scheme == 'https' || u.scheme == 'http') ? v : null;
  }

  /// Кем ещё представиться, если на первый запрос серверов не пришло.
  static const _fallbackAgents = [
    'v2rayN/7.13.8',
    'Hiddify/2.5.7',
    'clash-verge/v2.3.1',
  ];

  /// Один запрос подписки: свои правила перенаправлений, лимит размера.
  static Future<(http.StreamedResponse, List<int>)> _download(
      http.Client client, Uri uri, String ua, int limit) async {
    late http.StreamedResponse res;
    // Перенаправления проверяем сами: с https на http не идём (ссылка
    // с ключами ушла бы открытым текстом), на адреса самого устройства —
    // тоже. Идентификатор устройства отдаём только исходному серверу.
    var current = uri;
    for (var hop = 0;; hop++) {
      final req = http.Request('GET', current)
        ..followRedirects = false
        ..headers['User-Agent'] = ua
        ..headers['Accept'] = '*/*';
      // Идентификатор устройства для панелей с лимитом устройств (3x-ui,
      // Remnawave): без него такая подписка отвечает 404. Это случайное
      // число, созданное при установке Nexus, — не серийный номер.
      if (deviceId != null && current.host == uri.host) {
        req.headers['X-HWID'] = deviceId!;
        req.headers['X-Device-OS'] = switch (Platform.operatingSystem) {
          'android' => 'Android',
          'ios' => 'iOS',
          'macos' => 'macOS',
          'linux' => 'Linux',
          _ => 'Windows',
        };
        req.headers['X-Device-Model'] = 'Nexus';
        final ver = Platform.operatingSystemVersion;
        req.headers['X-Ver-OS'] = ver.length > 60 ? ver.substring(0, 60) : ver;
      }
      res = await client.send(req).timeout(const Duration(seconds: 20));
      if (!const [301, 302, 303, 307, 308].contains(res.statusCode)) break;
      await res.stream.drain<void>().catchError((_) {});
      final loc = res.headers['location'];
      final next = loc == null ? null : current.resolve(loc);
      if (next == null || hop >= 5) {
        throw Exception(tr('Сервер подписки отвечает бесконечными перенаправлениями'));
      }
      if (!(next.scheme == 'https' || next.scheme == 'http') ||
          (current.scheme == 'https' && next.scheme == 'http')) {
        throw Exception(tr('Сервер подписки перенаправил на незащищённый адрес — загрузка остановлена'));
      }
      if (_isLoopback(next.host)) {
        throw Exception(tr('Подписка указывает на адрес этого устройства — загрузка остановлена'));
      }
      current = next;
    }
    if (res.statusCode == 404) {
      await res.stream.drain<void>().catchError((_) {});
      if (res.headers['x-hwid-max-devices-reached'] == 'true') {
        throw Exception(tr('Лимит устройств подписки исчерпан — отключите старое устройство в боте или попросите увеличить лимит'));
      }
      throw Exception(tr('Подписка не найдена (404) — проверьте ссылку: возможно, она устарела, клиент удалён или срок истёк'));
    }
    if (res.statusCode != 200) {
      await res.stream.drain<void>().catchError((_) {});
      throw Exception(tr('Сервер ответил кодом {0}', [res.statusCode]));
    }
    final bytes = <int>[];
    await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > limit) {
        throw Exception(tr('Подписка слишком большая (больше 8 МБ)'));
      }
    }
    return (res, bytes);
  }

  /// Загружает подписку и обновляет [sub] (трафик, срок, название).
  /// [url] — запасной адрес вместо основного (сама подписка не меняется).
  static Future<FetchResult> fetch(Subscription sub,
      {String? proxy, String? url}) async {
    final uri = Uri.tryParse(url ?? sub.url);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      throw Exception(tr('Ссылка подписки должна начинаться с https://'));
    }
    if (_isLoopback(uri.host)) {
      throw Exception(tr('Подписка указывает на адрес этого устройства — загрузка остановлена'));
    }
    // Читаем потоком и обрываем на 8 МБ: «бесконечный» ответ сервера
    // не должен съесть память устройства.
    const limit = 8 * 1024 * 1024;
    // proxy — «user:pass@127.0.0.1:port» временного туннеля Nexus.
    final http.Client client = proxy == null
        ? http.Client()
        : IOClient(HttpClient()..findProxy = (_) => 'PROXY $proxy');
    late http.StreamedResponse res;
    List<ServerProfile>? servers;
    String? why;
    try {
      // Панели отдают разный формат в зависимости от приложения
      // (User-Agent): ссылки, Xray JSON, Clash, sing-box — или пустой ответ
      // «незнакомому» клиенту. Если в ответе нет серверов, спрашиваем ещё
      // раз, представившись другими популярными клиентами.
      for (final ua in [userAgent, ..._fallbackAgents]) {
        final (r, bytes) = await _download(client, uri, ua, limit);
        res = r;
        // Большую подписку (сотни серверов, JSON-конфиги) разбираем в
        // отдельном изоляте, чтобы не подвисал интерфейс.
        final subId = sub.id;
        final parsed = bytes.length > 64 * 1024
            ? await Isolate.run(() => _parseBody(bytes, subId))
            : _parseBody(bytes, subId);
        if (parsed.servers.isNotEmpty) {
          servers = parsed.servers;
          break;
        }
        why ??= parsed.why;
      }
    } finally {
      client.close();
    }
    if (servers == null) {
      throw Exception(why ?? tr('В подписке не найдено ни одного сервера'));
    }

    applyUserInfo(sub, res.headers['subscription-userinfo']);
    sub.updateHours = updateHours(res.headers['profile-update-interval']);

    // Тексты из заголовков сервера ограничиваем по длине.
    String? cap(String? v, int n) =>
        v == null ? null : (v.length > n ? '${v.substring(0, n)}…' : v);
    final title = cap(_decodeHeader(res.headers['profile-title']), 60);
    if (title != null && title.isNotEmpty) {
      sub.title = title;
    } else if (sub.title == 'Подписка') {
      sub.title = titleFromUrl(sub.url);
    }
    sub.supportUrl = _safeUrl(_decodeHeader(res.headers['support-url']));
    sub.webPageUrl =
        _safeUrl(_decodeHeader(res.headers['profile-web-page-url']));
    sub.announce = cap(_decodeHeader(res.headers['announce']), 500);
    sub.updatedAt = DateTime.now();

    return FetchResult(servers, sub);
  }
}
