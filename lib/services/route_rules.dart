import 'dart:convert';

import '../l10n.dart';
import '../models.dart';

/// Свои правила маршрутизации (P2-6): тип, значение, действие; порядок —
/// приоритет (сверху важнее). Хранятся в настройках как список JSON.
enum RuleKind { domain, full, keyword, ip, geoip, geosite, process }

enum RuleAction { proxy, direct, block }

class RouteRule {
  RouteRule(this.kind, this.value, this.action, {this.enabled = true});

  final RuleKind kind;
  final String value;
  final RuleAction action;
  bool enabled;

  Map<String, dynamic> toJson() => {
        't': kind.name,
        'v': value,
        'a': action.name,
        if (!enabled) 'off': true,
      };

  static RouteRule? fromJson(Object? j) {
    if (j is! Map) return null;
    final k = RuleKind.values.where((e) => e.name == j['t']).firstOrNull;
    final a = RuleAction.values.where((e) => e.name == j['a']).firstOrNull;
    final v = normalizeRuleValue(k, '${j['v'] ?? ''}');
    if (k == null || a == null || v == null) return null;
    return RouteRule(k, v, a, enabled: j['off'] != true);
  }

  /// Значение для Xray: «domain:x», «full:x», «keyword:x», «geoip:ru»…
  String get xray => switch (kind) {
        RuleKind.domain => 'domain:$value',
        RuleKind.full => 'full:$value',
        RuleKind.keyword => 'keyword:$value',
        RuleKind.ip => value,
        RuleKind.geoip => 'geoip:$value',
        RuleKind.geosite => 'geosite:$value',
        RuleKind.process => value,
      };

  /// Поле правила Xray, куда идёт значение.
  String get field => switch (kind) {
        RuleKind.ip || RuleKind.geoip => 'ip',
        RuleKind.process => 'process',
        _ => 'domain',
      };

  String get outbound => switch (action) {
        RuleAction.proxy => 'proxy',
        RuleAction.direct => 'direct',
        RuleAction.block => 'block',
      };

  /// «сайт и поддомены: ozon.ru → напрямую».
  String describe() => '${kind.title}: $value → ${action.title}';

  @override
  bool operator ==(Object o) =>
      o is RouteRule && o.kind == kind && o.value == value && o.action == action;

  @override
  int get hashCode => Object.hash(kind, value, action);
}

extension RuleKindInfo on RuleKind {
  String get title => switch (this) {
        RuleKind.domain => tr('Сайт и поддомены'),
        RuleKind.full => tr('Точный адрес сайта'),
        RuleKind.keyword => tr('Слово в адресе'),
        RuleKind.ip => tr('IP или подсеть'),
        RuleKind.geoip => tr('Страна (по IP)'),
        RuleKind.geosite => tr('Категория сайтов'),
        RuleKind.process => tr('Программа'),
      };

  String get example => switch (this) {
        RuleKind.domain => 'ozon.ru',
        RuleKind.full => 'www.example.com',
        RuleKind.keyword => 'google',
        RuleKind.ip => '10.0.0.0/8',
        RuleKind.geoip => 'ru',
        RuleKind.geosite => 'category-ads-all',
        RuleKind.process => 'Discord.exe',
      };
}

extension RuleActionInfo on RuleAction {
  String get title => switch (this) {
        RuleAction.proxy => tr('через VPN'),
        RuleAction.direct => tr('напрямую'),
        RuleAction.block => tr('блокировать'),
      };
}

/// Проверка и приведение значения к виду, который примет Xray. null — не
/// годится (иначе ядро отвергло бы весь конфиг).
String? normalizeRuleValue(RuleKind? k, String raw) {
  if (k == null) return null;
  var v = raw.trim();
  if (v.isEmpty || v.length > 253) return null;
  switch (k) {
    case RuleKind.domain:
    case RuleKind.full:
      v = v.toLowerCase().replaceFirst(RegExp(r'^[a-z][a-z0-9+.-]*://'), '');
      v = v.split('/').first.replaceFirst(RegExp(r'^\*?\.'), '');
      if (v.contains(':')) v = v.split(':').first;
      return RegExp(r'^[a-z0-9_-]+(\.[a-z0-9_-]+)+$').hasMatch(v) ? v : null;
    case RuleKind.keyword:
      v = v.toLowerCase();
      return RegExp(r'^[a-z0-9.-]{2,}$').hasMatch(v) ? v : null;
    case RuleKind.ip:
      if (isIpRule(v)) return v;
      // IPv6 и подсети IPv6.
      final p = v.split('/');
      if (p.length <= 2 && p[0].contains(':') &&
          RegExp(r'^[0-9a-fA-F:]+$').hasMatch(p[0]) &&
          (p.length == 1 || (int.tryParse(p[1]) ?? 999) <= 128)) {
        return v.toLowerCase();
      }
      return null;
    case RuleKind.geoip:
    case RuleKind.geosite:
      v = v.toLowerCase().replaceFirst(RegExp(r'^geo(ip|site):'), '');
      return RegExp(r'^[a-z0-9!@_-]{1,40}$').hasMatch(v) ? v : null;
    case RuleKind.process:
      v = v.split(RegExp(r'[\\/]')).last;
      return RegExp(r'^[\w .+-]{1,80}$').hasMatch(v) ? v : null;
  }
}

/// Перенос старых «Своих правил» (два списка) в новый вид: сначала
/// «напрямую», потом «через VPN» — в том же порядке, что раньше в конфиге.
List<RouteRule> migrateRules(List<String> direct, List<String> proxy) => [
      for (final (list, a) in [(direct, RuleAction.direct), (proxy, RuleAction.proxy)])
        for (final v in list)
          if (RouteRule.fromJson({
            't': isIpRule(v) ? 'ip' : 'domain',
            'v': v,
            'a': a.name,
          })
              case final r?)
            r,
    ];

/// Правила Xray из своих правил, по порядку. Соседние правила с тем же
/// полем и действием объединяются (меньше правил — быстрее ядро).
/// Программы — только на компьютере ([desktop]).
List<Map<String, dynamic>> rulesToXray(List<RouteRule> rules, {required bool desktop}) {
  final out = <Map<String, dynamic>>[];
  for (final r in rules) {
    if (!r.enabled) continue;
    if (r.kind == RuleKind.process && !desktop) continue;
    final last = out.isEmpty ? null : out.last;
    if (last != null &&
        last['outboundTag'] == r.outbound &&
        last.containsKey(r.field) &&
        last.length == 4) {
      (last[r.field] as List).add(r.xray);
      continue;
    }
    out.add({
      'type': 'field',
      r.field: [r.xray],
      'outboundTag': r.outbound,
      'ruleTag': 'user-${out.length}',
    });
  }
  return out;
}

/// Правило [later] никогда не сработает: его перекрывает [earlier] (то же
/// или более широкое условие выше по списку).
bool covers(RouteRule earlier, RouteRule later) {
  if (!earlier.enabled) return false;
  if (earlier.kind == later.kind && earlier.value == later.value) return true;
  final e = earlier.value, l = later.value;
  switch ((earlier.kind, later.kind)) {
    case (RuleKind.domain, RuleKind.domain):
    case (RuleKind.domain, RuleKind.full):
      return l == e || l.endsWith('.$e');
    case (RuleKind.keyword, RuleKind.domain):
    case (RuleKind.keyword, RuleKind.full):
    case (RuleKind.keyword, RuleKind.keyword):
      return l.contains(e);
    case (RuleKind.ip, RuleKind.ip):
      return _cidrContains(e, l);
    default:
      return false;
  }
}

bool _cidrContains(String outer, String inner) {
  if (!isIpRule(outer) || !isIpRule(inner)) return false;
  int ip(String s) => s.split('/').first.split('.').fold(0, (a, b) => (a << 8) | int.parse(b));
  int len(String s) => s.contains('/') ? int.parse(s.split('/')[1]) : 32;
  final lo = len(outer), li = len(inner);
  if (li < lo) return false;
  final mask = lo == 0 ? 0 : (0xFFFFFFFF << (32 - lo)) & 0xFFFFFFFF;
  return (ip(outer) & mask) == (ip(inner) & mask);
}

/// Конфликты: номер правила (с 0) → что его перекрывает.
Map<int, String> findConflicts(List<RouteRule> rules) {
  final out = <int, String>{};
  for (var j = 0; j < rules.length; j++) {
    if (!rules[j].enabled) continue;
    for (var i = 0; i < j; i++) {
      if (covers(rules[i], rules[j])) {
        out[j] = rules[i].action == rules[j].action
            ? tr('Лишнее: правило {0} уже делает то же самое', [i + 1])
            : tr('Не сработает: его перекрывает правило {0} ({1})', [i + 1, rules[i].action.title]);
        break;
      }
    }
  }
  return out;
}

/// Экспорт: JSON Nexus (можно вставить на другом устройстве).
String exportRules(List<RouteRule> rules) => const JsonEncoder.withIndent('  ')
    .convert({'nexusRules': 1, 'rules': rules.map((r) => r.toJson()).toList()});

/// Импорт: JSON Nexus; правила Clash («DOMAIN-SUFFIX,x.com,DIRECT»);
/// маршрутизация v2rayN/Xray ([{outboundTag, domain, ip}]); или просто
/// список сайтов/IP — тогда действие [fallback].
List<RouteRule> importRules(String text, {RuleAction fallback = RuleAction.proxy}) {
  final t = text.trim();
  final out = <RouteRule>[];
  void add(RuleKind k, String v, RuleAction a) {
    final n = normalizeRuleValue(k, v);
    if (n != null && out.length < 1000) out.add(RouteRule(k, n, a));
  }

  RuleAction? action(String s) {
    final l = s.toLowerCase();
    if (l == 'direct') return RuleAction.direct;
    if (l == 'reject' || l == 'block' || l.startsWith('reject')) return RuleAction.block;
    if (l == 'proxy' || l.isNotEmpty) return RuleAction.proxy;
    return null;
  }

  if (t.startsWith('{') || t.startsWith('[')) {
    try {
      final j = jsonDecode(t);
      if (j is Map && j['rules'] is List && j['nexusRules'] != null) {
        for (final r in j['rules'] as List) {
          final x = RouteRule.fromJson(r);
          if (x != null) out.add(x);
        }
        return out;
      }
      final list = j is List ? j : (j is Map ? (j['rules'] as List? ?? const []) : const []);
      for (final r in list.whereType<Map>()) {
        final a = action('${r['outboundTag'] ?? 'proxy'}') ?? fallback;
        for (final d in (r['domain'] as List? ?? const []).map((e) => '$e')) {
          if (d.startsWith('full:')) {
            add(RuleKind.full, d.substring(5), a);
          } else if (d.startsWith('keyword:')) {
            add(RuleKind.keyword, d.substring(8), a);
          } else if (d.startsWith('geosite:')) {
            add(RuleKind.geosite, d.substring(8), a);
          } else {
            add(RuleKind.domain, d.replaceFirst('domain:', ''), a);
          }
        }
        for (final i in (r['ip'] as List? ?? const []).map((e) => '$e')) {
          i.startsWith('geoip:')
              ? add(RuleKind.geoip, i.substring(6), a)
              : add(RuleKind.ip, i, a);
        }
      }
      return out;
    } catch (_) {}
  }
  for (var line in t.split(RegExp(r'\r?\n'))) {
    line = line.trim().replaceFirst(RegExp(r'^-\s*'), '');
    if (line.isEmpty || line.startsWith('#') || line.startsWith('//')) continue;
    final p = line.split(',').map((e) => e.trim()).toList();
    if (p.length >= 3) {
      final a = action(p[2]) ?? fallback;
      switch (p[0].toUpperCase()) {
        case 'DOMAIN-SUFFIX':
          add(RuleKind.domain, p[1], a);
        case 'DOMAIN':
          add(RuleKind.full, p[1], a);
        case 'DOMAIN-KEYWORD':
          add(RuleKind.keyword, p[1], a);
        case 'IP-CIDR':
        case 'IP-CIDR6':
          add(RuleKind.ip, p[1], a);
        case 'GEOIP':
          add(RuleKind.geoip, p[1], a);
        case 'GEOSITE':
          add(RuleKind.geosite, p[1], a);
        case 'PROCESS-NAME':
          add(RuleKind.process, p[1], a);
      }
      continue;
    }
    for (final v in parseRuleList(line)) {
      add(isIpRule(v) ? RuleKind.ip : RuleKind.domain, v, fallback);
    }
  }
  return out;
}
