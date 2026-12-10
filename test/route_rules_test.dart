// Свои правила (P2-6) и инспектор маршрутов (P2-3).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/config_builder.dart';
import 'package:nexus/services/route_inspector.dart';
import 'package:nexus/services/route_rules.dart';

final _vless = ServerProfile(
    id: 'v',
    link: 'vless://11111111-2222-3333-4444-555555555555@1.2.3.4:443?type=tcp&security=reality'
        '&pbk=Z84J2IelR9ch3k8VtlVhhs5ycBUlXA7wHBWcBrjqnAw&fp=chrome&sni=www.google.com&sid=ab#V',
    name: 'v',
    protocol: 'VLESS',
    host: '1.2.3.4',
    port: 443);

Map<String, dynamic> _cfg(List<RouteRule> rules, {RoutingMode routing = RoutingMode.smart}) =>
    jsonDecode(buildXrayConfig(_vless, routing: routing, desktop: true, userRules: rules))
        as Map<String, dynamic>;

void main() {
  group('правила', () {
    test('миграция старых списков: сначала «напрямую», потом «через VPN»', () {
      final r = migrateRules(['bank.ru', '10.0.0.0/8'], ['youtube.com']);
      expect(r.map((e) => e.describe()), [
        contains('bank.ru'),
        contains('10.0.0.0/8'),
        contains('youtube.com'),
      ]);
      expect(r[1].kind, RuleKind.ip);
      expect(r[2].action, RuleAction.proxy);
    });

    test('настройки без «rules» переносят старые списки; новые — сохраняются', () {
      final old = AppSettings.fromJsonString(
          jsonEncode({'customProxy': ['x.com'], 'customDirect': ['y.ru']}));
      expect(old.rules.length, 2);
      old.setRules([...old.rules, RouteRule(RuleKind.geoip, 'cn', RuleAction.block)]);
      final back = AppSettings.fromJsonString(old.toJsonString());
      expect(back.rules.length, 3);
      expect(back.rules.last.kind, RuleKind.geoip);
      expect(back.customProxy, ['x.com']);
    });

    test('в конфиге — по порядку, соседние объединяются, блок добавляет blackhole', () {
      final c = _cfg([
        RouteRule(RuleKind.domain, 'a.com', RuleAction.direct),
        RouteRule(RuleKind.domain, 'b.com', RuleAction.direct),
        RouteRule(RuleKind.ip, '1.1.1.0/24', RuleAction.proxy),
        RouteRule(RuleKind.geosite, 'category-ads-all', RuleAction.block),
        RouteRule(RuleKind.domain, 'off.com', RuleAction.block, enabled: false),
      ]);
      final rules = (c['routing']['rules'] as List).cast<Map>();
      final user = rules.where((r) => '${r['ruleTag']}'.startsWith('user')).toList();
      expect(user.length, 3);
      expect(user[0]['domain'], ['domain:a.com', 'domain:b.com']);
      expect(user[2]['outboundTag'], 'block');
      expect((c['outbounds'] as List).any((o) => o['tag'] == 'block'), isTrue);
      expect(jsonEncode(c).contains('off.com'), isFalse);
    });

    test('конфликты: перекрытые правила находятся', () {
      final c = findConflicts([
        RouteRule(RuleKind.domain, 'google.com', RuleAction.proxy),
        RouteRule(RuleKind.full, 'mail.google.com', RuleAction.direct),
        RouteRule(RuleKind.ip, '10.0.0.0/8', RuleAction.direct),
        RouteRule(RuleKind.ip, '10.1.0.0/16', RuleAction.direct),
        RouteRule(RuleKind.domain, 'other.com', RuleAction.direct),
      ]);
      expect(c.keys, [1, 3]);
      expect(c[1], contains('перекрывает правило 1'));
      expect(c[3], contains('Лишнее'));
    });

    test('импорт Clash, v2rayN и простого списка; экспорт туда и обратно', () {
      final clash = importRules('''
- DOMAIN-SUFFIX,ozon.ru,DIRECT
- IP-CIDR,8.8.8.0/24,PROXY
- GEOIP,CN,REJECT
- DOMAIN-KEYWORD,ads,REJECT
''');
      expect(clash.length, 4);
      expect(clash[2].kind, RuleKind.geoip);
      expect(clash[2].action, RuleAction.block);
      final v2 = importRules(jsonEncode([
        {'outboundTag': 'direct', 'domain': ['domain:vk.com', 'full:x.ru'], 'ip': ['geoip:ru']},
      ]));
      expect(v2.map((r) => r.kind), [RuleKind.domain, RuleKind.full, RuleKind.geoip]);
      final plain = importRules('a.com\n1.2.3.4', fallback: RuleAction.direct);
      expect(plain.every((r) => r.action == RuleAction.direct), isTrue);
      final back = importRules(exportRules(clash));
      expect(back, clash);
    });

    test('мусор не превращается в правило', () {
      expect(normalizeRuleValue(RuleKind.domain, 'не сайт'), isNull);
      expect(normalizeRuleValue(RuleKind.ip, '999.1.1.1'), isNull);
      expect(normalizeRuleValue(RuleKind.domain, 'https://www.Ozon.ru/path'), 'www.ozon.ru');
      expect(normalizeRuleValue(RuleKind.ip, '2001:db8::/32'), '2001:db8::/32');
    });
  });

  group('инспектор', () {
    test('домен из своего правила — по своему правилу', () async {
      final c = _cfg([RouteRule(RuleKind.domain, 'ozon.ru', RuleAction.block)]);
      final v = await RouteInspector().inspect(c, 'https://www.ozon.ru/x');
      expect(v.outbound, 'block');
      expect(v.why, contains('Ваше правило'));
    });

    test('умный режим: YouTube через VPN, .ru напрямую, локальная сеть напрямую', () async {
      final c = _cfg(const []);
      final i = RouteInspector();
      expect((await i.inspect(c, 'youtube.com')).outbound, 'proxy');
      expect((await i.inspect(c, 'youtube.com')).ruleTag, 'nx-slowed');
      expect((await i.inspect(c, 'gosuslugi.ru')).outbound, 'direct');
      expect((await i.inspect(c, '192.168.1.1')).ruleTag, 'nx-private');
      // Неизвестный сайт без IP — по умолчанию через VPN.
      final d = await i.inspect(c, 'example.org');
      expect(d.outbound, 'proxy');
      expect(d.ruleIndex, -1);
    });

    test('«Только заблокированное»: обычный сайт — напрямую', () async {
      final c = _cfg(const [], routing: RoutingMode.blocked);
      final v = await RouteInspector().inspect(c, 'example.org');
      expect(v.outbound, 'direct');
      expect(v.ruleTag, 'nx-rest-direct');
    });

    test('IP-правило срабатывает по адресу домена', () async {
      final c = _cfg([RouteRule(RuleKind.ip, '93.184.0.0/16', RuleAction.direct)],
          routing: RoutingMode.global);
      final v = await RouteInspector()
          .inspect(c, 'example.com', resolve: (_) async => ['93.184.216.34']);
      expect(v.outbound, 'direct');
      expect(v.ips, ['93.184.216.34']);
    });

    test('разбор ввода', () {
      expect(parseTarget('https://Example.com:8443/x').domain, 'example.com');
      expect(parseTarget('https://Example.com:8443/x').port, 8443);
      expect(parseTarget('1.2.3.4').ip, '1.2.3.4');
      expect(parseTarget('[2001:db8::1]:443').ip, '2001:db8::1');
      expect(cidrMatch('2001:db8::/32', '2001:db8::1'), isTrue);
      expect(cidrMatch('10.0.0.0/8', '11.0.0.1'), isFalse);
    });

    test('база geosite читается (protobuf)', () async {
      // GeoSiteList{entry: GeoSite{code:'TEST', domain:[{type:2,'example.com'},{type:3,'full.org'}]}}
      List<int> ld(int field, List<int> body) => [field << 3 | 2, body.length, ...body];
      List<int> dom(int type, String v) => [0x08, type, ...ld(2, utf8.encode(v))];
      final site = [...ld(1, utf8.encode('TEST')), ...ld(2, dom(2, 'example.com')), ...ld(2, dom(3, 'full.org'))];
      final other = ld(1, utf8.encode('OTHER'));
      final bytes = Uint8List.fromList([...ld(1, other), ...ld(1, site)]);
      final dir = await Directory.systemTemp.createTemp('geo');
      await File('${dir.path}/geosite.dat').writeAsBytes(bytes);
      final cfg = {
        'outbounds': [{'tag': 'proxy'}],
        'routing': {
          'rules': [
            {'type': 'field', 'domain': ['geosite:test'], 'outboundTag': 'direct', 'ruleTag': 'user-0'},
          ],
        },
      };
      final i = RouteInspector(geoDir: dir.path);
      expect((await i.inspect(cfg, 'www.example.com')).outbound, 'direct');
      expect((await i.inspect(cfg, 'full.org')).outbound, 'direct');
      expect((await i.inspect(cfg, 'sub.full.org')).outbound, 'proxy');
    });
  });
}
