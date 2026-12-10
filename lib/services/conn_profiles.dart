import '../l10n.dart';
import '../models.dart';
import 'route_rules.dart';

/// Профиль подключения (P3-2): именованный набор настроек маршрутизации,
/// DNS, защиты и выбора сервера. Не привязан к протоколу и серверу.
class ConnProfile {
  ConnProfile({
    required this.id,
    required this.name,
    required this.routing,
    required this.dns,
    required this.blockAds,
    required this.antiBlock,
    required this.antiBlockFast,
    required this.pickProfile,
    required this.rules,
  });

  final String id;
  String name;
  RoutingMode routing;
  String dns;
  bool blockAds, antiBlock, antiBlockFast;
  String pickProfile;
  List<RouteRule> rules;

  /// Снимок текущих настроек.
  factory ConnProfile.capture(AppSettings s, {required String id, required String name}) =>
      ConnProfile(
        id: id,
        name: name,
        routing: s.routing,
        dns: s.dns,
        blockAds: s.blockAds,
        antiBlock: s.antiBlock,
        antiBlockFast: s.antiBlockFast,
        pickProfile: s.pickProfile,
        rules: [...s.rules],
      );

  /// Записать профиль в настройки.
  void applyTo(AppSettings s) {
    s
      ..routing = routing
      ..dns = dns
      ..blockAds = blockAds
      ..antiBlock = antiBlock
      ..antiBlockFast = antiBlockFast
      ..pickProfile = pickProfile
      ..setRules([...rules]);
  }

  /// Настройки отличаются от профиля (его меняли после выбора).
  bool differsFrom(AppSettings s) =>
      s.routing != routing ||
      s.dns != dns ||
      s.blockAds != blockAds ||
      s.antiBlock != antiBlock ||
      s.antiBlockFast != antiBlockFast ||
      s.pickProfile != pickProfile ||
      s.rules.length != rules.length ||
      [for (var i = 0; i < rules.length; i++) s.rules[i] == rules[i] && s.rules[i].enabled == rules[i].enabled]
          .contains(false);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'routing': routing.name,
        'dns': dns,
        'ads': blockAds,
        'anti': antiBlock,
        'antiFast': antiBlockFast,
        'pick': pickProfile,
        'rules': rules.map((r) => r.toJson()).toList(),
      };

  static ConnProfile? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['name'] is! String) return null;
    return ConnProfile(
      id: j['id'] as String,
      name: (j['name'] as String).trim().isEmpty ? '—' : j['name'] as String,
      routing: RoutingMode.values.where((r) => r.name == j['routing']).firstOrNull ?? RoutingMode.smart,
      dns: j['dns'] as String? ?? 'cloudflare',
      blockAds: j['ads'] == true,
      antiBlock: j['anti'] == true,
      antiBlockFast: j['antiFast'] == true,
      pickProfile: j['pick'] as String? ?? 'balanced',
      rules: ((j['rules'] as List?) ?? const []).map(RouteRule.fromJson).whereType<RouteRule>().toList(),
    );
  }
}

/// Готовые шаблоны: стартуют от текущих настроек (свои правила остаются)
/// и меняют то, ради чего профиль нужен. Всё можно поменять потом.
List<ConnProfile> profileTemplates(AppSettings s) {
  ConnProfile make(String id, String name, void Function(ConnProfile p) f) {
    final p = ConnProfile.capture(s, id: id, name: name);
    f(p);
    return p;
  }

  return [
    make('gaming', tr('Игры'), (p) {
      p.pickProfile = 'gaming';
      // Маскировка добавляет задержку к каждому новому соединению.
      p.antiBlock = false;
      p.routing = RoutingMode.smart;
    }),
    make('streaming', tr('Видео'), (p) {
      p.pickProfile = 'streaming';
      p.blockAds = true;
      p.routing = RoutingMode.smart;
    }),
    make('work', tr('Работа'), (p) {
      p.pickProfile = 'stability';
      // Рабочие и российские сервисы — напрямую, через VPN — только
      // заблокированное.
      p.routing = RoutingMode.blocked;
      p.blockAds = false;
    }),
    make('privacy', tr('Приватность'), (p) {
      p.pickProfile = 'privacy';
      p.routing = RoutingMode.global;
      p.blockAds = true;
      p.dns = 'quad9';
    }),
  ];
}
