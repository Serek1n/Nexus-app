import 'dart:io';
import 'dart:typed_data';

import '../l10n.dart';
import 'config_builder.dart';

/// Инспектор маршрутов (P2-3): какое правило сработает для адреса, куда
/// пойдёт соединение и почему. Считает по тем же правилам, что Nexus
/// отдаёт ядру (собранный конфиг), — по порядку, как Xray.
class RouteVerdict {
  RouteVerdict({
    required this.target,
    required this.outbound,
    required this.ruleTag,
    required this.ruleIndex,
    required this.why,
    this.ips = const [],
    this.notes = const [],
  });

  final String target;

  /// 'proxy', 'direct', 'block', 'auto' (балансировщик «Авто»).
  final String outbound;
  final String? ruleTag;

  /// Номер правила в конфиге (с 0); -1 — ни одно не подошло.
  final int ruleIndex;

  /// Объяснение простым языком.
  final String why;
  final List<String> ips;
  final List<String> notes;
}

/// Человеческие названия встроенных правил Nexus (ruleTag в конфиге).
String ruleTitle(String? tag) => switch (tag) {
      'nx-private' => tr('Локальная сеть и служебные адреса — всегда напрямую'),
      'nx-ads' => tr('Блокировка рекламы'),
      'nx-slowed' => tr('Сервисы, замедленные или заблокированные в России (YouTube, Instagram, Discord…) — всегда через VPN'),
      'nx-ru-domains' => tr('Российские сайты (.ru, .рф, VK, Яндекс, Госуслуги) — напрямую'),
      'nx-ru-ip' => tr('Российские IP-адреса — напрямую'),
      'nx-blocked' => tr('Список заблокированных в России сайтов — через VPN'),
      'nx-blocked-ip' => tr('Telegram и DNS — через VPN'),
      'nx-rest-direct' => tr('Всё остальное в режиме «Только заблокированное» — напрямую'),
      'nx-apps-direct' => tr('Программы «напрямую»'),
      'nx-apps-proxy' => tr('Программы «через VPN»'),
      'nx-dns' => tr('DNS-запросы — во встроенный DNS ядра'),
      'nx-auto' => tr('Всё остальное — через «Авто»'),
      final String t when t.startsWith('user') => tr('Ваше правило'),
      _ => tr('Правило без названия'),
    };

/// Разбирает ввод: домен, IP, «домен:порт», ссылку.
({String? domain, String? ip, int port}) parseTarget(String raw) {
  var t = raw.trim().toLowerCase().replaceFirst(RegExp(r'^[a-z][a-z0-9+.-]*://'), '');
  t = t.split('/').first;
  var port = 443;
  final v6 = RegExp(r'^\[([0-9a-f:]+)\](?::(\d+))?$').firstMatch(t);
  if (v6 != null) {
    return (domain: null, ip: v6[1], port: int.tryParse(v6[2] ?? '') ?? 443);
  }
  if (RegExp(r'^[0-9a-f:]+$').hasMatch(t) && t.contains(':') && t.split(':').length > 2) {
    return (domain: null, ip: t, port: 443);
  }
  final m = RegExp(r'^(.+):(\d{1,5})$').firstMatch(t);
  if (m != null) {
    t = m[1]!;
    port = int.parse(m[2]!);
  }
  if (InternetAddress.tryParse(t) != null) return (domain: null, ip: t, port: port);
  return (domain: t.isEmpty ? null : t, ip: null, port: port);
}

class RouteInspector {
  RouteInspector({this.geoDir, this.tunnel = true});

  /// Папка с geoip.dat / geosite.dat / nexus-blocked.dat (null — нет).
  final String? geoDir;

  /// Трафик идёт через TUN (Android VPN, iOS, TUN на компьютере): ядро знает
  /// и домен (из TLS), и IP. В режиме прокси IP-правила проверяются, только
  /// если ни одно правило по домену не подошло (IPIfNonMatch).
  final bool tunnel;

  final _geo = <String, _GeoSet?>{};

  /// [config] — собранный конфиг ядра; [ips] — адреса домена (если уже
  /// известны). [resolve] — как узнать адреса домена.
  Future<RouteVerdict> inspect(
    Map<String, dynamic> config,
    String input, {
    Future<List<String>> Function(String domain)? resolve,
  }) async {
    final t = parseTarget(input);
    final notes = <String>[];
    final routing = (config['routing'] as Map?) ?? const {};
    final rules = ((routing['rules'] as List?) ?? const []).whereType<Map>().toList();
    final strategy = '${routing['domainStrategy'] ?? 'AsIs'}';
    var ips = <String>[if (t.ip != null) t.ip!];
    if (t.domain != null && resolve != null) {
      try {
        ips = await resolve(t.domain!);
      } catch (_) {}
      if (ips.isEmpty) notes.add(tr('Адрес домена не найден — правила по IP не проверялись'));
    }

    Future<int?> pass({required bool useDomain, required bool useIp}) async {
      for (var i = 0; i < rules.length; i++) {
        final r = rules[i];
        if (r['inboundTag'] != null) continue; // служебные (DNS, статистика)
        if (r['process'] != null) continue; // программа — по адресу не узнать
        if (r['port'] != null && !_portMatch('${r['port']}', t.port)) continue;
        final doms = (r['domain'] as List?)?.map((e) => '$e').toList();
        final ipl = (r['ip'] as List?)?.map((e) => '$e').toList();
        bool? dm, im;
        if (doms != null) {
          dm = useDomain && t.domain != null && await _anyDomain(doms, t.domain!);
        }
        if (ipl != null) {
          im = useIp && ips.isNotEmpty && await _anyIp(ipl, ips);
        }
        // Условия одного правила складываются через «и».
        final conds = [dm, im].whereType<bool>();
        if (conds.isEmpty) {
          if (r['network'] != null) return i;
          continue;
        }
        if (conds.every((c) => c)) return i;
      }
      return null;
    }

    int? hit;
    if (tunnel) {
      hit = await pass(useDomain: true, useIp: true);
    } else {
      hit = await pass(useDomain: true, useIp: t.domain == null);
      if (hit == null && t.domain != null && strategy == 'IPIfNonMatch') {
        hit = await pass(useDomain: false, useIp: true);
      }
      if (t.domain != null) {
        notes.add(tr('Режим прокси: правила по IP срабатывают, только если ни одно правило по сайту не подошло'));
      }
    }
    if (rules.any((r) => r['process'] != null)) {
      notes.add(tr('Правила для программ здесь не учитываются — они зависят от того, какая программа подключается'));
    }

    final target = t.domain ?? t.ip ?? input;
    if (hit == null) {
      final first = (config['outbounds'] as List?)?.whereType<Map>().firstOrNull;
      final tag = '${first?['tag'] ?? 'proxy'}';
      final out = tag.startsWith(kAutoPrefix) ? 'auto' : tag;
      return RouteVerdict(
        target: target,
        outbound: out,
        ruleTag: null,
        ruleIndex: -1,
        why: tr('Ни одно правило не подошло — по умолчанию {0}', [_where(out)]),
        ips: ips,
        notes: notes,
      );
    }
    final r = rules[hit];
    final out = r['balancerTag'] != null ? 'auto' : '${r['outboundTag'] ?? 'proxy'}';
    final tag = r['ruleTag'] as String?;
    return RouteVerdict(
      target: target,
      outbound: out,
      ruleTag: tag,
      ruleIndex: hit,
      why: '${ruleTitle(tag)} → ${_where(out)}',
      ips: ips,
      notes: notes,
    );
  }

  static String _where(String out) => switch (out) {
        'proxy' => tr('через VPN'),
        'auto' => tr('через «Авто» (лучший сервер пула)'),
        'direct' => tr('напрямую, мимо VPN'),
        'block' => tr('заблокировано'),
        'dns-out' => tr('во встроенный DNS'),
        _ => out,
      };

  static bool _portMatch(String spec, int port) {
    for (final part in spec.split(',')) {
      final p = part.trim().split('-');
      final a = int.tryParse(p[0]), b = int.tryParse(p.length > 1 ? p[1] : p[0]);
      if (a != null && b != null && port >= a && port <= b) return true;
    }
    return false;
  }

  Future<bool> _anyDomain(List<String> list, String d) async {
    for (final m in list) {
      if (m.startsWith('domain:')) {
        final v = m.substring(7);
        if (d == v || d.endsWith('.$v')) return true;
      } else if (m.startsWith('full:')) {
        if (d == m.substring(5)) return true;
      } else if (m.startsWith('keyword:')) {
        if (d.contains(m.substring(8))) return true;
      } else if (m.startsWith('regexp:')) {
        try {
          if (RegExp(m.substring(7)).hasMatch(d)) return true;
        } catch (_) {}
      } else if (m.startsWith('geosite:') || m.startsWith('ext:')) {
        final set = await _load(m, site: true);
        if (set != null && set.matchDomain(d)) return true;
      } else if (d.contains(m)) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _anyIp(List<String> list, List<String> ips) async {
    for (final m in list) {
      if (m.startsWith('geoip:') || m.startsWith('ext:')) {
        final set = await _load(m, site: false);
        if (set != null && ips.any(set.matchIp)) return true;
      } else if (ips.any((ip) => cidrMatch(m, ip))) {
        return true;
      }
    }
    return false;
  }

  /// «geosite:ru», «geoip:ru», «ext:file.dat:code» → набор из файла.
  Future<_GeoSet?> _load(String m, {required bool site}) async {
    if (_geo.containsKey(m)) return _geo[m];
    String file, code;
    if (m.startsWith('ext:')) {
      final p = m.substring(4).split(':');
      if (p.length < 2) return _geo[m] = null;
      file = p[0];
      code = p[1];
    } else {
      file = site ? 'geosite.dat' : 'geoip.dat';
      code = m.substring(m.indexOf(':') + 1);
    }
    _GeoSet? set;
    final dir = geoDir;
    if (dir != null) {
      final f = File('$dir${Platform.pathSeparator}$file');
      if (await f.exists()) {
        try {
          set = _GeoSet.read(await f.readAsBytes(), code, site: site);
        } catch (_) {}
      }
    }
    return _geo[m] = set;
  }

  /// Базы, которые понадобились, но не нашлись на устройстве.
  List<String> get missingBases =>
      [for (final e in _geo.entries) if (e.value == null) e.key];
}

/// IP [ip] входит в подсеть [cidr] (IPv4 и IPv6).
bool cidrMatch(String cidr, String ip) {
  final p = cidr.split('/');
  final net = InternetAddress.tryParse(p[0]);
  final addr = InternetAddress.tryParse(ip);
  if (net == null || addr == null || net.rawAddress.length != addr.rawAddress.length) {
    return false;
  }
  final bits = p.length > 1 ? int.tryParse(p[1]) ?? -1 : net.rawAddress.length * 8;
  return _prefixEq(net.rawAddress, addr.rawAddress, bits);
}

bool _prefixEq(List<int> a, List<int> b, int bits) {
  if (bits < 0 || bits > a.length * 8) return false;
  for (var i = 0; i < bits ~/ 8; i++) {
    if (a[i] != b[i]) return false;
  }
  final rem = bits % 8;
  if (rem == 0) return true;
  final mask = (0xFF << (8 - rem)) & 0xFF;
  return (a[bits ~/ 8] & mask) == (b[bits ~/ 8] & mask);
}

/// Одна категория из geosite/geoip (.dat, protobuf v2ray).
class _GeoSet {
  final plain = <String>[];
  final regex = <RegExp>[];
  final root = <String>{};
  final full = <String>{};
  final cidrs = <(Uint8List, int)>[];

  bool matchDomain(String d) {
    if (full.contains(d)) return true;
    var x = d;
    while (true) {
      if (root.contains(x)) return true;
      final i = x.indexOf('.');
      if (i < 0) break;
      x = x.substring(i + 1);
    }
    if (plain.any(d.contains)) return true;
    return regex.any((r) => r.hasMatch(d));
  }

  bool matchIp(String ip) {
    final a = InternetAddress.tryParse(ip);
    if (a == null) return false;
    final raw = a.rawAddress;
    return cidrs.any((c) => c.$1.length == raw.length && _prefixEq(c.$1, raw, c.$2));
  }

  static _GeoSet? read(Uint8List b, String code, {required bool site}) {
    final want = code.split('@').first.toUpperCase();
    final r = _Pb(b);
    while (!r.done) {
      final (field, len) = r.lenField();
      if (len == null) {
        r.skipLast();
        continue;
      }
      if (field != 1) {
        r.pos += len;
        continue;
      }
      final entry = _Pb(Uint8List.sublistView(r.buf, r.pos, r.pos + len));
      r.pos += len;
      // Код категории идёт первым полем — не разбираем чужие записи целиком.
      final (f1, l1) = entry.lenField();
      if (f1 != 1 || l1 == null) continue;
      final c = String.fromCharCodes(entry.buf, entry.pos, entry.pos + l1);
      entry.pos += l1;
      if (c.toUpperCase() != want) continue;
      final set = _GeoSet();
      while (!entry.done) {
        final (f, l) = entry.lenField();
        if (l == null) {
          entry.skipLast();
          continue;
        }
        if (f != 2) {
          entry.pos += l;
          continue;
        }
        final item = _Pb(Uint8List.sublistView(entry.buf, entry.pos, entry.pos + l));
        entry.pos += l;
        if (site) {
          var type = 0;
          String? value;
          while (!item.done) {
            final key = item.varint();
            final fn = key >> 3, wt = key & 7;
            if (fn == 1 && wt == 0) {
              type = item.varint();
            } else if (fn == 2 && wt == 2) {
              final n = item.varint();
              value = String.fromCharCodes(item.buf, item.pos, item.pos + n);
              item.pos += n;
            } else {
              item.skip(wt);
            }
          }
          if (value == null) continue;
          switch (type) {
            case 0:
              set.plain.add(value);
            case 1:
              try {
                set.regex.add(RegExp(value));
              } catch (_) {}
            case 2:
              set.root.add(value);
            case 3:
              set.full.add(value);
          }
        } else {
          Uint8List? ip;
          var prefix = 0;
          while (!item.done) {
            final key = item.varint();
            final fn = key >> 3, wt = key & 7;
            if (fn == 1 && wt == 2) {
              final n = item.varint();
              ip = Uint8List.fromList(item.buf.sublist(item.pos, item.pos + n));
              item.pos += n;
            } else if (fn == 2 && wt == 0) {
              prefix = item.varint();
            } else {
              item.skip(wt);
            }
          }
          if (ip != null) set.cidrs.add((ip, prefix));
        }
      }
      return set;
    }
    return null;
  }
}

/// Минимальный читатель protobuf.
class _Pb {
  _Pb(this.buf);
  final Uint8List buf;
  int pos = 0;
  int _lastWt = 0;

  bool get done => pos >= buf.length;

  int varint() {
    var shift = 0, v = 0;
    while (true) {
      final x = buf[pos++];
      v |= (x & 0x7F) << shift;
      if (x < 0x80) return v;
      shift += 7;
    }
  }

  /// (номер поля, длина) для поля с длиной; длина null — другой тип.
  (int, int?) lenField() {
    final key = varint();
    _lastWt = key & 7;
    if (_lastWt == 2) return (key >> 3, varint());
    return (key >> 3, null);
  }

  void skipLast() => skip(_lastWt);

  void skip(int wt) {
    switch (wt) {
      case 0:
        varint();
      case 1:
        pos += 8;
      case 2:
        pos += varint();
      case 5:
        pos += 4;
      default:
        pos = buf.length;
    }
  }
}
