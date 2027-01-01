import 'dart:convert';
import 'dart:math';

import 'package:flutter_v2ray_client/flutter_v2ray.dart';

import 'net_probe.dart';
import 'naive_profile.dart';
import '../models.dart';
import '../l10n.dart';
import 'route_rules.dart';

/// Локальные порты ядра на Windows.
const kSocksPort = 10808;
const kHttpPort = 10809;

/// Порты, на которых ядро Windows реально слушает сейчас
/// (если 10808/10809 заняты другой программой — запасные).
int activeSocksPort = kSocksPort;
int activeHttpPort = kHttpPort;

const _privateNets = [
  '10.0.0.0/8',
  '172.16.0.0/12',
  '192.168.0.0/16',
  '127.0.0.0/8',
  '169.254.0.0/16',
  '100.64.0.0/10',
  'fc00::/7',
  'fe80::/10',
  '::1/128',
];

/// Собирает JSON-конфиг Xray из ссылки сервера.
///
/// [desktop] — добавить SOCKS+HTTP входы для системного прокси Windows.
String buildXrayConfig(
  ServerProfile server, {
  required RoutingMode routing,
  required bool desktop,
  bool lockLocalProxy = false,
  List<String> customProxy = const [],
  List<String> customDirect = const [],
  List<RouteRule>? userRules,
  bool blockAds = false,
  bool antiBlock = false,
  bool antiBlockFast = false,
  String? socksAccount,
  List<String> appsProxy = const [],
  List<String> appsDirect = const [],
  String dns = 'cloudflare',
}) {
  // WireGuard и NaiveProxy не разбираются плагином. Для них используем
  // обычный каркас и подставляем нужный исходящий транспорт.
  Map<String, dynamic>? outbound;
  if (isWireguardLink(server.link)) {
    outbound = wireguardOutbound(server.link);
    if (outbound == null) throw Exception('Неполная ссылка WireGuard');
  } else if (isNaiveLink(server.link)) {
    if (!desktop) {
      throw Exception(tr('NaiveProxy доступен на компьютере в режиме системного прокси'));
    }
    if (parseNaiveLink(server.link) == null) {
      throw FormatException(tr('Некорректная ссылка NaiveProxy'));
    }
    outbound = {
      'tag': 'proxy',
      'protocol': naiveOutboundProtocol,
      'settings': {'link': server.link},
    };
  }
  final parsed = V2ray.parseFromURL(outbound == null
      ? server.link
      : 'vless://00000000-0000-0000-0000-000000000000@127.0.0.1:1?security=none');
  final cfg =
      jsonDecode(parsed.getFullConfiguration()) as Map<String, dynamic>;
  if (outbound != null) {
    cfg['outbounds'] = [
      outbound,
      ...(cfg['outbounds'] as List).where((o) => !(o is Map && o['tag'] == 'proxy')),
    ];
  }

  // Журнал посещённых сайтов (access log) не ведём: в «Журнале» Nexus
  // остаются только ошибки и предупреждения ядра.
  cfg['log'] = {'loglevel': 'warning', 'access': 'none'};

  if (desktop) {
    cfg['inbounds'] = [
      {
        'tag': 'socks-in',
        'port': kSocksPort,
        'listen': '127.0.0.1',
        'protocol': 'socks',
        // С паролем — пользоваться прокси смогут только программы,
        // которым его дали (Telegram получает его кнопкой в настройках).
        'settings': socksAccount == null || !socksAccount.contains(':')
            ? {'auth': 'noauth', 'udp': true}
            : {
                'auth': 'password',
                'udp': true,
                'accounts': [
                  {
                    'user': socksAccount.split(':').first,
                    'pass': socksAccount.substring(socksAccount.indexOf(':') + 1),
                  },
                ],
              },
        'sniffing': {
          'enabled': true,
          'destOverride': ['http', 'tls', 'quic'],
          'routeOnly': true,
        },
      },
      {
        'tag': 'http-in',
        'port': kHttpPort,
        'listen': '127.0.0.1',
        'protocol': 'http',
        'settings': <String, dynamic>{},
        'sniffing': {
          'enabled': true,
          'destOverride': ['http', 'tls'],
          'routeOnly': true,
        },
      },
    ];
  } else {
    // На Android включаем sniffing, чтобы правила по доменам работали в VPN-режиме.
    final inbounds = (cfg['inbounds'] as List?) ?? [];
    for (final ib in inbounds) {
      if (ib is Map<String, dynamic>) {
        ib['sniffing'] = {
          'enabled': true,
          'destOverride': ['http', 'tls', 'quic'],
          'routeOnly': true,
        };
        // В режиме VPN локальный SOCKS не нужен приложениям. Без пароля любое
        // приложение на телефоне могло бы через него узнать IP сервера или
        // обнаружить VPN — закрываем его случайным логином и паролем.
        if (lockLocalProxy && ib['protocol'] == 'socks') {
          final settings =
              (ib['settings'] as Map?)?.cast<String, dynamic>() ?? {};
          settings['auth'] = 'password';
          settings['accounts'] = [
            {'user': _randomToken(), 'pass': _randomToken()},
          ];
          settings['udp'] = false;
          ib['settings'] = settings;
        } else if (socksAccount != null &&
            socksAccount.contains(':') &&
            ib['protocol'] == 'socks') {
          // Режим «только прокси» с паролем: приложения, которым дали
          // логин и пароль, пользуются им, остальные — нет.
          final settings =
              (ib['settings'] as Map?)?.cast<String, dynamic>() ?? {};
          settings['auth'] = 'password';
          settings['accounts'] = [
            {
              'user': socksAccount.split(':').first,
              'pass': socksAccount.substring(socksAccount.indexOf(':') + 1),
            },
          ];
          ib['settings'] = settings;
        }
      }
    }
  }

  // Стабильность на мобильной сети: TCP keep-alive не даёт оператору
  // молча закрыть простаивающее соединение (NAT).
  // domainStrategy здесь не задаём: тогда адрес сервера резолвился бы через
  // DNS самого Xray, а тот идёт через этот же сервер — замкнутый круг,
  // и серверы с доменом вместо IP переставали отвечать.
  for (final ob in (cfg['outbounds'] as List? ?? [])) {
    if (ob is Map<String, dynamic> && ob['tag'] == 'proxy') {
      final ss = (ob['streamSettings'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{};
      final so = (ss['sockopt'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{};
      so['tcpKeepAliveIdle'] = 30;
      so['tcpKeepAliveInterval'] = 15;
      so.remove('domainStrategy');
      ss['sockopt'] = so;
      ob['streamSettings'] = ss;
    }
  }

  _flattenOutboundSettings(cfg);
  _patchHysteria2(cfg, server.link);
  _patchShareParams(cfg, server.link);
  if (antiBlock) _addFragment(cfg, fast: antiBlockFast);

  // DNS-over-HTTPS: запросы Xray зашифрованы и идут через сервер —
  // провайдер не видит и не может подменить ответы. Адреса — IP, поэтому
  // отдельный DNS для начального подключения не нужен.
  final d = kDnsProviders[dns] ?? kDnsProviders['cloudflare']!;
  cfg['dns'] = {
    // Сначала DNS-over-HTTPS; обычный адрес того же сервиса — запасной и
    // для приложений внутри VPN (их запросы тоже идут через сервер).
    'servers': ['https://${d.ip}/dns-query', d.ip],
    'queryStrategy': 'UseIPv4',
  };

  final rules = <Map<String, dynamic>>[
    {
      'type': 'field',
      'ip': _privateNets,
      'outboundTag': 'direct',
      'ruleTag': 'nx-private',
    },
  ];

  // Свои правила пользователя — важнее всех остальных.
  void custom(List<String> items, String tag) {
    // IP — только настоящий адрес или подсеть: «2ip.ru» и «4pda.to» —
    // сайты, а не адреса (иначе ядро отвергает весь конфиг).
    final ips = items.where(isIpRule).toList();
    final doms = items
        .where((e) => !isIpRule(e))
        .map((e) => 'domain:$e')
        .toList();
    if (doms.isNotEmpty) {
      rules.add({'type': 'field', 'domain': doms, 'outboundTag': tag, 'ruleTag': 'user-$tag'});
    }
    if (ips.isNotEmpty) {
      rules.add({'type': 'field', 'ip': ips, 'outboundTag': tag, 'ruleTag': 'user-$tag-ip'});
    }
  }

  if (userRules != null) {
    // Свои правила по порядку (route_rules.dart).
    rules.addAll(rulesToXray(userRules, desktop: desktop));
  } else {
    custom(customDirect, 'direct');
    custom(customProxy, 'proxy');
  }

  // Windows: программы через VPN или напрямую (по имени процесса).
  // Ядро сравнивает имена с учётом регистра, а пользователь пишет как
  // придётся — добавляем частые варианты написания.
  List<String> variants(List<String> names) => {
        for (final n in names) ...[
          n,
          n.toLowerCase(),
          if (n.isNotEmpty) n[0].toUpperCase() + n.substring(1).toLowerCase(),
        ],
      }.toList();
  if (desktop && appsDirect.isNotEmpty) {
    rules.add({
      'type': 'field',
      'process': variants(appsDirect),
      'outboundTag': 'direct',
      'ruleTag': 'nx-apps-direct',
    });
  }
  if (desktop && appsProxy.isNotEmpty) {
    rules.add({
      'type': 'field',
      'process': variants(appsProxy),
      'outboundTag': 'proxy',
      'ruleTag': 'nx-apps-proxy',
    });
  }

  // Реклама и трекеры — в «чёрную дыру». Свои правила выше, поэтому
  // нужный сайт можно вернуть, добавив его в «Свои правила».
  final needBlock = blockAds ||
      (userRules ?? const []).any((r) => r.enabled && r.action == RuleAction.block);
  if (needBlock) {
    final obs = (cfg['outbounds'] as List?) ?? [];
    if (!obs.any((o) => o is Map && o['tag'] == 'block')) {
      obs.add({'tag': 'block', 'protocol': 'blackhole'});
      cfg['outbounds'] = obs;
    }
  }
  if (blockAds) {
    final obs = (cfg['outbounds'] as List?) ?? [];
    if (!obs.any((o) => o is Map && o['tag'] == 'block')) {
      obs.add({'tag': 'block', 'protocol': 'blackhole'});
      cfg['outbounds'] = obs;
    }
    // Компактный список (крупные рекламные сети и трекеры, ~30 КБ).
    // Полный category-ads-all — ~150 000 доменов: ядро съедало на нём
    // лишние ~20 МБ, и на iPhone система закрывала VPN.
    rules.add({
      'type': 'field',
      'domain': [
        kHasAdsList
            ? 'ext:$kBlockedListFile:nexus-ads'
            : 'geosite:category-ads-all',
      ],
      'outboundTag': 'block',
      'ruleTag': 'nx-ads',
    });
  }

  rules.add({
    'type': 'field',
    'domain': [for (final host in NetProbe.delayHosts) 'full:$host'],
    'outboundTag': 'proxy',
    'ruleTag': 'nx-probe',
  });

  if (routing == RoutingMode.smart) {
    // Сервисы, заблокированные или замедленные в России, — всегда через
    // сервер. Их CDN часто стоят у российских провайдеров (кэш YouTube,
    // узлы TikTok), и правило «российские IP напрямую» отправило бы видео
    // мимо VPN: YouTube тормозит, TikTok не грузит ленту.
    rules.add({
      'type': 'field',
      'domain': _alwaysProxy,
      'outboundTag': 'proxy',
      'ruleTag': 'nx-slowed',
    });
    // Российские сайты и IP — напрямую, всё остальное — через Nexus.
    rules.addAll([
      {
        'type': 'field',
        'domain': [
          'domain:ru',
          'domain:su',
          'domain:xn--p1ai', // .рф
          'domain:xn--d1acj3b', // .дети
          'domain:moscow',
          'domain:yandex.net',
          'domain:yandex.com',
          'domain:vk.com',
          'domain:userapi.com',
          'domain:vkuser.net',
          'domain:mycdn.me',
          'domain:gosuslugi.ru',
        ],
        'outboundTag': 'direct',
        'ruleTag': 'nx-ru-domains',
      },
      {
        'type': 'field',
        'ip': ['geoip:ru'],
        'outboundTag': 'direct',
        'ruleTag': 'nx-ru-ip',
      },
    ]);
  }

  if (routing == RoutingMode.blocked) {
    // «Только заблокированное»: через сервер — заблокированные и
    // недоступные из России сервисы, DNS-запросы и IP Telegram;
    // всё остальное — напрямую, как без VPN.
    final d = kDnsProviders[dns] ?? kDnsProviders['cloudflare']!;
    rules.addAll([
      {
        'type': 'field',
        'domain': [
          ..._alwaysProxy,
          ..._blockedOnly,
          // Полный список заблокированных в России сайтов (runetfreedom,
          // обновляется с каждой сборкой Nexus), если он есть в сборке.
          if (kHasBlockedList) 'ext:$kBlockedListFile:ru-blocked',
        ],
        'outboundTag': 'proxy',
        'ruleTag': 'nx-blocked',
      },
      {
        'type': 'field',
        'ip': ['geoip:telegram', '${d.ip}/32'],
        'outboundTag': 'proxy',
        'ruleTag': 'nx-blocked-ip',
      },
      {
        'type': 'field',
        'network': 'tcp,udp',
        'outboundTag': 'direct',
        'ruleTag': 'nx-rest-direct',
      },
    ]);
  }

  cfg['routing'] = {
    'domainStrategy':
        routing == RoutingMode.smart ? 'IPIfNonMatch' : 'AsIs',
    'rules': rules,
  };

  return jsonEncode(cfg);
}

bool isWireguardLink(String link) {
  final l = link.trimLeft().toLowerCase();
  return l.startsWith('wireguard://') || l.startsWith('wg://');
}

/// Ссылка WireGuard (формат v2rayN / Hiddify):
/// wireguard://<закрытый ключ>@адрес:порт?publickey=…&address=10.0.0.2/32
/// &reserved=1,2,3&mtu=1280&presharedkey=…#название.
/// null — в ссылке нет обязательного (ключей, адреса).
Map<String, dynamic>? wireguardOutbound(String link) {
  final Uri u;
  try {
    u = Uri.parse(link.trim().replaceFirst(
        RegExp(r'^wg://', caseSensitive: false), 'wireguard://'));
  } catch (_) {
    return null;
  }
  final q = {
    for (final e in u.queryParameters.entries) e.key.toLowerCase(): e.value.trim()
  };
  final secret = Uri.decodeComponent(u.userInfo).trim();
  final pub = q['publickey'] ?? q['public_key'] ?? q['peer'] ?? q['pk'];
  final addr = (q['address'] ?? q['ip'] ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .map((e) => e.contains('/') ? e : (e.contains(':') ? '$e/128' : '$e/32'))
      .toList();
  if (secret.isEmpty || pub == null || pub.isEmpty || u.host.isEmpty || addr.isEmpty) {
    return null;
  }
  final port = u.hasPort ? u.port : 51820;
  final host = u.host.contains(':') ? '[${u.host}]' : u.host;
  final reserved = (q['reserved'] ?? '')
      .split(',')
      .map((e) => int.tryParse(e.trim()))
      .whereType<int>()
      .where((v) => v >= 0 && v < 256)
      .toList();
  final mtu = int.tryParse(q['mtu'] ?? '');
  final psk = q['presharedkey'] ?? q['pre_shared_key'] ?? q['psk'];
  return {
    'tag': 'proxy',
    'protocol': 'wireguard',
    'settings': {
      // Без системного TUN-интерфейса: работает одинаково на Android и
      // Windows и не требует прав.
      'noKernelTun': true,
      'secretKey': secret,
      'address': addr,
      'peers': [
        {
          'publicKey': pub,
          'endpoint': '$host:$port',
          if (psk != null && psk.isNotEmpty) 'preSharedKey': psk,
          'keepAlive': 25,
        },
      ],
      if (mtu != null && mtu >= 576 && mtu <= 1500) 'mtu': mtu,
      if (reserved.length == 3) 'reserved': reserved,
      // Для Android и настольного kill switch: адрес WireGuard находится
      // в peers.endpoint, а поле address содержит адрес самого туннеля.
      'servers': [
        {'address': u.host, 'port': port},
      ],
    },
  };
}

/// DNS-сервисы: название и адрес (DoH по адресу — без отдельного DNS
/// для начального подключения).
const kDnsProviders = <String, ({String name, String ip})>{
  'cloudflare': (name: 'Cloudflare', ip: '1.1.1.1'),
  'google': (name: 'Google', ip: '8.8.8.8'),
  'quad9': (name: 'Quad9', ip: '9.9.9.9'),
  'adguard': (name: 'AdGuard', ip: '94.140.14.14'),
};

/// Режим «Авто»: несколько серверов в одном ядре. Xray сам раз в
/// [probeInterval] проверяет каждый (observatory) и отправляет новые соединения через
/// самый быстрый живой сервер (balancer leastPing). Упал сервер — трафик
/// уходит на следующий без переподключения.
///
/// [servers] — от лучшего к худшему; первый — запасной, пока проверка не
/// прошла. Серверы, ссылку которых не удалось разобрать, пропускаются.
String buildAutoConfig(
  List<ServerProfile> servers, {
  required RoutingMode routing,
  required bool desktop,
  bool lockLocalProxy = false,
  List<String> customProxy = const [],
  List<String> customDirect = const [],
  List<RouteRule>? userRules,
  bool blockAds = false,
  bool antiBlock = false,
  bool antiBlockFast = false,
  String probeInterval = '2m',
  String? socksAccount,
  List<String> appsProxy = const [],
  List<String> appsDirect = const [],
  String dns = 'cloudflare',
}) {
  Map<String, dynamic>? base;
  final proxies = <Map<String, dynamic>>[];
  for (var i = 0; i < servers.length; i++) {
    final s = servers[i];
    final Map<String, dynamic> c;
    try {
      c = jsonDecode(buildXrayConfig(
        s,
        routing: routing,
        desktop: desktop,
        lockLocalProxy: lockLocalProxy,
        customProxy: customProxy,
        customDirect: customDirect,
        userRules: userRules,
        blockAds: blockAds,
        antiBlock: antiBlock,
        antiBlockFast: antiBlockFast,
        socksAccount: socksAccount,
        appsProxy: appsProxy,
        appsDirect: appsDirect,
        dns: dns,
      )) as Map<String, dynamic>;
    } catch (_) {
      continue;
    }
    final ob = (c['outbounds'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((o) => o['tag'] == 'proxy')
        .firstOrNull;
    if (ob == null) continue;
    base ??= c;
    // Тег — номер сервера в списке: так по результатам проверки видно,
    // какой именно сервер сейчас самый быстрый.
    proxies.add({...ob, 'tag': '$kAutoPrefix$i'});
  }
  if (base == null) {
    throw Exception(tr('Не удалось разобрать ни один сервер подписки'));
  }
  // Серверы — первыми: плагин Android берёт адрес из первого исходящего.
  base['outbounds'] = [
    ...proxies,
    ...(base['outbounds'] as List)
        .where((o) => !(o is Map && o['tag'] == 'proxy')),
  ];
  final r = (base['routing'] as Map).cast<String, dynamic>();
  final rules = (r['rules'] as List).cast<Map<String, dynamic>>();
  for (final rule in rules) {
    if (rule['outboundTag'] == 'proxy') {
      rule.remove('outboundTag');
      rule['balancerTag'] = 'auto';
    }
  }
  // Всё, что не попало под правила, — тоже через балансировщик
  // (иначе Xray отправил бы это в первый исходящий напрямую).
  rules.add({'type': 'field', 'network': 'tcp,udp', 'balancerTag': 'auto', 'ruleTag': 'nx-auto'});
  r['rules'] = rules;
  r['balancers'] = [
    {
      'tag': 'auto',
      'selector': [kAutoPrefix],
      'strategy': {'type': 'leastPing'},
      'fallbackTag': proxies.first['tag'],
    },
  ];
  base['routing'] = r;
  base['observatory'] = {
    'subjectSelector': [kAutoPrefix],
    'probeURL': 'https://www.gstatic.com/generate_204',
    'probeInterval': probeInterval,
    'enableConcurrency': true,
  };
  return jsonEncode(base);
}

/// Статистика ядра (/debug/vars) без открытого порта: метрики доступны
/// только через вход [inboundTag] с паролем по адресу http://nexus-metrics/.
/// Раньше метрики слушали отдельный порт без пароля — любая программа на
/// устройстве могла читать статистику и профилировщик ядра.
void addPrivateMetrics(Map<String, dynamic> cfg, String inboundTag) {
  cfg['metrics'] = {'tag': kMetricsTag};
  final r = (cfg['routing'] as Map?)?.cast<String, dynamic>() ??
      <String, dynamic>{};
  final rules = ((r['rules'] as List?) ?? []).cast<dynamic>().toList();
  rules.insert(0, {
    'type': 'field',
    'inboundTag': [inboundTag],
    'domain': ['full:$kMetricsHost'],
    'outboundTag': kMetricsTag,
  });
  r['rules'] = rules;
  cfg['routing'] = r;
}

/// DNS программ из туннеля — во встроенный DNS ядра: он ходит через сервер
/// (DoH), провайдер не видит доменов и не может подменить ответ. Правило
/// ставится первым — раньше «частных сетей» и своих правил.
/// [inboundTag] — тег TUN-входа: 'tun' (Android, его добавляет плагин),
/// 'tun-in' (iOS и компьютеры).
void addDnsHijack(Map<String, dynamic> cfg, String inboundTag) {
  final outbounds = (cfg['outbounds'] as List?) ?? [];
  if (!outbounds.any((o) => o is Map && o['tag'] == 'dns-out')) {
    outbounds.add({'tag': 'dns-out', 'protocol': 'dns'});
  }
  cfg['outbounds'] = outbounds;
  final routing = (cfg['routing'] as Map?)?.cast<String, dynamic>() ??
      <String, dynamic>{};
  final rules = (routing['rules'] as List?) ?? [];
  rules.removeWhere((r) =>
      r is Map && r['outboundTag'] == 'dns-out' && r['port'] == '53');
  rules.insert(0, {
    'type': 'field',
    'inboundTag': [inboundTag],
    'port': '53',
    'outboundTag': 'dns-out',
    'ruleTag': 'nx-dns',
  });
  routing['rules'] = rules;
  cfg['routing'] = routing;
}

const kMetricsTag = 'nexus-metrics';
const kMetricsHost = 'nexus-metrics';

/// Разбор результатов проверки серверов «Авто» из /debug/vars:
/// тег → задержка в мс (-1 — не отвечает).
Map<String, int> parseObservatory(Object? obs) {
  if (obs is! Map) return const {};
  return {
    for (final e in obs.entries)
      if (e.value is Map)
        '${e.key}': ((e.value as Map)['alive'] == true)
            ? (((e.value as Map)['delay'] as num?)?.toInt() ?? -1)
            : -1,
  };
}

/// Префикс тегов серверов в режиме «Авто».
const kAutoPrefix = 'nx-';

/// Маскировка соединения (бывш. «Обход блокировок»): первый пакет соединения с сервером (TLS ClientHello)
/// режется на небольшие TCP-сегменты с паузами. Для сервера это обычный
/// поток TCP, а системам фильтрации провайдера сложнее распознать
/// подключение. Только для TCP-транспортов (Hysteria2 работает по UDP);
/// маски из ссылки 3x-ui (fm) не трогаем.
/// Маскировка: первый пакет (TLS ClientHello с именем сайта) режется на
/// куски по 100–200 байт. «Надёжная» — пауза 10–20 мс между всеми кусками
/// (≈+0,2 с к новому соединению); «Быстрая» — паузы только между первыми
/// тремя, остальные уходят сразу (≈+0,05 с). Имя сайта разрезано в обоих.
void _addFragment(Map<String, dynamic> cfg, {bool fast = false}) {
  for (final ob in (cfg['outbounds'] as List? ?? [])) {
    if (ob is! Map<String, dynamic> || ob['tag'] != 'proxy') continue;
    // Hysteria2 и WireGuard работают по UDP — им это не нужно.
    if (ob['protocol'] == 'hysteria' || ob['protocol'] == 'wireguard') continue;
    final ss = (ob['streamSettings'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    if (const ['kcp', 'mkcp', 'quic', 'hysteria'].contains(ss['network'])) {
      continue;
    }
    final fm = (ss['finalmask'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    if (fm['tcp'] != null) continue;
    fm['tcp'] = [
      {
        'type': 'fragment',
        'settings': fast
            ? {
                'packets': '1-1',
                'length': '100-200',
                'delays': ['10-20', '10-20', '10-20', '0'],
              }
            : {'packets': '1-1', 'length': '100-200', 'delay': '10-20'},
      },
    ];
    ss['finalmask'] = fm;
    ob['streamSettings'] = ss;
  }
}

/// Парсер ссылок ещё выдаёт вложенные настройки, удалённые в Xray 26.12.
void _flattenOutboundSettings(Map<String, dynamic> cfg) {
  for (final outbound in (cfg['outbounds'] as List).whereType<Map>()) {
    final protocol = outbound['protocol'];
    final settings = outbound['settings'];
    if (settings is! Map) continue;

    final legacyKey = switch (protocol) {
      'vless' || 'vmess' => 'vnext',
      'trojan' || 'shadowsocks' || 'socks' => 'servers',
      _ => null,
    };
    if (legacyKey != null) {
      final target = (settings[legacyKey] as List?)?.firstOrNull as Map?;
      if (target != null) {
        final user = (target['users'] as List?)?.firstOrNull as Map?;
        outbound['settings'] = {
          ...target,
          if (user != null) ...user,
        }..remove('users');
      }
    }
    // Парсер всегда отключает Mux. Отсутствие поля сохраняет это поведение.
    outbound.remove('mux');
  }
}

/// Hysteria2: плагин понимает не все параметры ссылки 3x-ui (alpn, obfs
/// salamander/gecko, mport, ech) — без них сервер не отвечает. Собираем
/// настройки так же, как это делает сама панель 3x-ui для Xray 26.
void _patchHysteria2(Map<String, dynamic> cfg, String link) {
  final scheme = link.split('://').first.toLowerCase();
  if (scheme != 'hysteria2' && scheme != 'hy2') return;
  final uri = Uri.tryParse(link.trim());
  if (uri == null) return;
  final q = uri.queryParameters;
  String? p(List<String> keys) {
    for (final k in keys) {
      final v = q[k]?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  for (final ob in (cfg['outbounds'] as List? ?? [])) {
    if (ob is! Map<String, dynamic> || ob['tag'] != 'proxy') continue;
    final ss = (ob['streamSettings'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final tls = (ss['tlsSettings'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    tls['alpn'] = (p(['alpn']) ?? 'h3')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final sni = p(['sni', 'peer']);
    if (sni != null) tls['serverName'] = sni;
    final fp = p(['fp']);
    if (fp != null) tls['fingerprint'] = fp;
    final ech = p(['ech']);
    if (ech != null) tls['echConfigList'] = ech;
    final vcn = p(['vcn']);
    if (vcn != null) tls['verifyPeerCertByName'] = vcn;
    final pin = p(['pinSHA256', 'pcs']);
    if (pin != null) tls['pinnedPeerCertSha256'] = pin;
    tls.removeWhere((_, v) => v == null);
    ss['security'] = 'tls';
    ss['tlsSettings'] = tls;

    final hs = (ss['hysteriaSettings'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    hs['version'] = 2;
    hs['auth'] ??= Uri.decodeComponent(uri.userInfo);
    hs['udpIdleTimeout'] ??= 60;
    hs.removeWhere((_, v) => v == null);
    ss['hysteriaSettings'] = hs;

    final fm = (ss['finalmask'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final udp = List<dynamic>.from(fm['udp'] as List? ?? const []);
    bool has(String type) =>
        udp.any((m) => m is Map && m['type'] == type);

    final obfs = p(['obfs'])?.toLowerCase();
    final pw = p(['obfs-password', 'obfs_password', 'obfsPassword']);
    if ((obfs == 'salamander' || obfs == 'gecko') && pw != null &&
        !has('salamander')) {
      final settings = <String, dynamic>{'password': pw};
      if (obfs == 'gecko') {
        final mn = int.tryParse(p(['minPacketSize']) ?? '');
        final mx = int.tryParse(p(['maxPacketSize']) ?? '');
        if (mn != null && mx != null && mn >= 1 && mx >= mn && mx <= 2048) {
          settings['packetSize'] = '$mn-$mx';
        }
      }
      udp.add({'type': 'salamander', 'settings': settings});
    }
    final mport = p(['mport']);
    if (mport != null && !has('udphop')) {
      udp.add({
        'type': 'udphop',
        'settings': {
          'mode': 'intervalremote',
          'interval': '5-10',
          'remotePorts': mport,
        },
      });
    }
    if (udp.isNotEmpty) {
      fm['udp'] = udp;
      ss['finalmask'] = fm;
    }
    // TCP keep-alive к QUIC не относится.
    final so = (ss['sockopt'] as Map?)?.cast<String, dynamic>();
    so?.remove('tcpKeepAliveIdle');
    so?.remove('tcpKeepAliveInterval');
    if (so != null && so.isEmpty) ss.remove('sockopt');
    ob['streamSettings'] = ss;
  }
}

/// VLESS / Trojan / Shadowsocks: параметры ссылок 3x-ui, которые плагин
/// пропускает. Без них часть серверов просто не отвечает:
/// ech, cs (шифры TLS), fm (finalmask —
/// фрагментация и шумы), доп. настройки XHTTP и authority у gRPC.
void _patchShareParams(Map<String, dynamic> cfg, String link) {
  final scheme = link.split('://').first.toLowerCase();
  if (!const ['vless', 'trojan', 'ss'].contains(scheme)) return;
  final qi = link.indexOf('?');
  if (qi < 0) return;
  var query = link.substring(qi + 1);
  final hi = query.indexOf('#');
  if (hi >= 0) query = query.substring(0, hi);
  Map<String, String> q;
  try {
    q = Uri.splitQueryString(query);
  } catch (_) {
    return;
  }
  String? p(String k) {
    final v = q[k]?.trim();
    return v == null || v.isEmpty ? null : v;
  }

  for (final ob in (cfg['outbounds'] as List? ?? [])) {
    if (ob is! Map<String, dynamic> || ob['tag'] != 'proxy') continue;
    final ss = (ob['streamSettings'] as Map?)?.cast<String, dynamic>();
    if (ss == null) continue;

    final tls = (ss['tlsSettings'] as Map?)?.cast<String, dynamic>();
    if (tls != null) {
      if (p('ech') != null) tls['echConfigList'] = p('ech');
      if (p('cs') != null) tls['cipherSuites'] = p('cs');
      ss['tlsSettings'] = tls;
    }
    final re = (ss['realitySettings'] as Map?)?.cast<String, dynamic>();
    if (re != null) {
      // pqv (ML-DSA-65) намеренно не применяем: если сервер не подписывает
      // сертификат (ключ в панели сгенерирован, но не включён или сменился),
      // Xray отвергает соединение целиком. Обычная проверка Reality остаётся.
      re.remove('mldsa65Verify');
      if ((re['fingerprint'] as String?)?.isEmpty ?? true) {
        re['fingerprint'] = 'chrome';
      }
      ss['realitySettings'] = re;
    }
    final fm = p('fm');
    if (fm != null && ss['finalmask'] == null) {
      try {
        final parsed = jsonDecode(fm);
        if (parsed is Map) ss['finalmask'] = parsed;
      } catch (_) {}
    }
    if (ss['network'] == 'xhttp') {
      final xh = (ss['xhttpSettings'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{};
      final xpb = p('x_padding_bytes') ?? p('xPaddingBytes');
      if (xpb != null) xh['xPaddingBytes'] = xpb;
      for (final k in const [
        'scMaxEachPostBytes',
        'scMinPostsIntervalMs',
        'uplinkChunkSize'
      ]) {
        if (p(k) != null) xh[k] = p(k);
      }
      ss['xhttpSettings'] = xh;
    }
    // HTTPUpgrade: парсер ссылок его не знает — без этого терялись путь
    // и адрес, и сервер не подключался.
    if (ss['network'] == 'httpupgrade') {
      ss['httpupgradeSettings'] = {
        'path': p('path') ?? '/',
        if (p('host') != null) 'host': p('host'),
      };
    }
    if (ss['network'] == 'grpc' && p('authority') != null) {
      final g = (ss['grpcSettings'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{};
      g['authority'] = p('authority');
      ss['grpcSettings'] = g;
    }
    ob['streamSettings'] = ss;
  }
}

const _alwaysProxy = [
  // YouTube и видео Google
  'domain:youtube.com', 'domain:youtu.be', 'domain:googlevideo.com',
  'domain:ytimg.com', 'domain:ggpht.com', 'domain:youtube-nocookie.com',
  'domain:youtubei.googleapis.com',
  // TikTok
  'domain:tiktok.com', 'domain:tiktokv.com', 'domain:tiktokcdn.com',
  'domain:tiktokcdn-eu.com', 'domain:tiktokcdn-us.com', 'domain:tiktokw.us',
  'domain:ttwstatic.com', 'domain:byteoversea.com', 'domain:ibytedtos.com',
  'domain:ibyteimg.com', 'domain:muscdn.com', 'domain:musical.ly',
  'domain:byteintlapi.com', 'domain:tiktokv.us', 'domain:tiktokv.eu',
  // Instagram, Facebook
  'domain:instagram.com', 'domain:cdninstagram.com', 'domain:facebook.com',
  'domain:fbcdn.net', 'domain:fb.com', 'domain:whatsapp.net',
  // X (Twitter)
  'domain:twitter.com', 'domain:x.com', 'domain:twimg.com', 'domain:t.co',
  // Discord
  'domain:discord.com', 'domain:discord.gg', 'domain:discordapp.com',
  'domain:discordapp.net', 'domain:discord.media',
  // Прочее часто заблокированное
  'domain:linkedin.com', 'domain:licdn.com', 'domain:medium.com',
  'domain:signal.org', 'domain:telegram.org', 'domain:t.me',
  'domain:patreon.com', 'domain:soundcloud.com',
];

/// Файл со списком заблокированных сайтов (tool/make_blocked_dat.py).
/// Сборка на GitHub кладёт его рядом с гео-базами и ставит BLOCKED_DAT=true.
const kBlockedListFile = 'nexus-blocked.dat';
const kHasBlockedList = bool.fromEnvironment('BLOCKED_DAT');

/// В том же файле — компактный список рекламы NEXUS-ADS
/// (tool/add_ads_list.py, сборка ставит ADS_DAT=true).
const kHasAdsList = bool.fromEnvironment('ADS_DAT');

/// Дополнительно для «Только заблокированное»: сервисы, которые сами не
/// пускают пользователей из России (в «Умном режиме» они и так идут
/// через VPN как зарубежные).
const _blockedOnly = [
  // ИИ-сервисы
  'domain:openai.com', 'domain:chatgpt.com', 'domain:oaistatic.com',
  'domain:oaiusercontent.com', 'domain:anthropic.com', 'domain:claude.ai',
  'domain:gemini.google.com', 'domain:aistudio.google.com',
  'domain:perplexity.ai', 'domain:copilot.microsoft.com',
  // Музыка и видео
  'domain:spotify.com', 'domain:scdn.co', 'domain:spotifycdn.com',
  'domain:netflix.com', 'domain:nflxvideo.net', 'domain:nflximg.net',
  'domain:nflxext.com', 'domain:twitch.tv', 'domain:ttvnw.net',
  'domain:jtvnw.net', 'domain:vimeo.com', 'domain:vimeocdn.com',
  // Сервисы, закрытые для России, и прочее заблокированное
  'domain:telegram.me', 'domain:telesco.pe', 'domain:tdesktop.com',
  'domain:threads.net', 'domain:reddit.com', 'domain:redd.it',
  'domain:redditmedia.com', 'domain:redditstatic.com',
  'domain:notion.so', 'domain:notion.site', 'domain:canva.com',
  'domain:figma.com', 'domain:protonvpn.com', 'domain:proton.me',
  'domain:rutracker.org', 'domain:archive.org', 'domain:quora.com',
  'domain:deviantart.com', 'domain:viber.com', 'domain:snapchat.com',
  'domain:pinterest.com', 'domain:pinimg.com', 'domain:tumblr.com',
  'domain:grok.com', 'domain:x.ai',
];

String _randomToken() {
  final r = Random.secure();
  const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  return List.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
}
