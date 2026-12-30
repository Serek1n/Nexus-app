// Конфиги Nexus для ядра: каждый протокол × режим маршрутизации × платформа.
// Тест сохраняет конфиги в папку XRAY_CONFIG_DIR (если задана); CI затем
// проверяет каждый настоящим ядром: `xray run -test` (см. build.yml).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/config_builder.dart';
import 'package:nexus/services/subscription_service.dart';

const _uuid = '11111111-2222-3333-4444-555555555555';
const _pbk = 'Z84J2IelR9ch3k8VtlVhhs5ycBUlXA7wHBWcBrjqnAw';
final _wgPriv = base64.encode(List.filled(32, 7));
final _wgPub = base64.encode(List.filled(32, 9));

final links = <String, String>{
  'vless-reality':
      'vless://$_uuid@1.2.3.4:443?type=tcp&security=reality&pbk=$_pbk&fp=chrome&sni=www.google.com&sid=ab12&flow=xtls-rprx-vision#R',
  'vless-ws-tls':
      'vless://$_uuid@ex.com:443?type=ws&security=tls&sni=ex.com&path=%2Fws&host=ex.com#WS',
  'vless-xhttp':
      'vless://$_uuid@ex.com:443?type=xhttp&security=tls&sni=ex.com&path=%2Fx&mode=auto#XH',
  'vless-grpc':
      'vless://$_uuid@ex.com:443?type=grpc&security=tls&sni=ex.com&serviceName=svc#G',
  'vless-httpupgrade':
      'vless://$_uuid@ex.com:443?type=httpupgrade&security=tls&sni=ex.com&path=%2Fup&host=cdn.ex.com#HU',
  'vmess-ws': 'vmess://${base64.encode(utf8.encode(jsonEncode({
        'v': '2',
        'ps': 'VM',
        'add': 'ex.com',
        'port': '443',
        'id': _uuid,
        'aid': '0',
        'scy': 'auto',
        'net': 'ws',
        'type': 'none',
        'host': 'ex.com',
        'path': '/vm',
        'tls': 'tls',
        'sni': 'ex.com'
      })))}',
  'trojan-tcp': 'trojan://secret@ex.com:443?security=tls&sni=ex.com#T',
  'ss-2022':
      'ss://${base64Url.encode(utf8.encode('2022-blake3-aes-128-gcm:${base64.encode(List.filled(16, 1))}')).replaceAll('=', '')}@1.2.3.4:8388#SS',
  'ss-chacha':
      'ss://${base64Url.encode(utf8.encode('chacha20-ietf-poly1305:pw')).replaceAll('=', '')}@1.2.3.4:8388#SS2',
  'hysteria2':
      'hysteria2://pass@5.6.7.8:443?sni=ex.com&obfs=salamander&obfs-password=zz&mport=20000-30000#H',
  'socks': 'socks://dXNlcjpwYXNz@example.com:1080#SOCKS',
  'wireguard':
      'wireguard://${Uri.encodeComponent(_wgPriv)}@1.2.3.4:2408?publickey=${Uri.encodeComponent(_wgPub)}&address=10.0.0.2/32&mtu=1280#WG',
};

void main() {
  final dir = Platform.environment['XRAY_CONFIG_DIR'];
  for (final e in links.entries) {
    for (final routing in RoutingMode.values) {
      for (final platform in const ['desktop', 'android']) {
        test('${e.key} · ${routing.name} · $platform', () {
          final s = profileFromLink(e.value);
          expect(s, isNotNull, reason: 'ссылка не разобрана');
          final cfg = jsonDecode(buildXrayConfig(s!,
              routing: routing,
              desktop: platform == 'desktop',
              lockLocalProxy: platform == 'android',
              blockAds: true,
              antiBlock: routing == RoutingMode.global,
              customDirect: const ['2ip.ru', '10.0.0.0/8'],
              customProxy: const ['example.org'])) as Map<String, dynamic>;
          if (platform == 'android') addDnsHijack(cfg, 'tun');
          expect(
              (cfg['outbounds'] as List)
                  .cast<Map>()
                  .any((o) => o['tag'] == 'proxy'),
              isTrue);
          if (dir != null) {
            File('$dir/${e.key}.${routing.name}.$platform.json')
              ..createSync(recursive: true)
              ..writeAsStringSync(jsonEncode(cfg));
          }
        });
      }
    }
  }

  for (final platform in const ['desktop', 'android']) {
    test('auto · $platform', () {
      final cfg = jsonDecode(buildAutoConfig(
        [for (final link in links.values) profileFromLink(link)!],
        routing: RoutingMode.smart,
        desktop: platform == 'desktop',
        lockLocalProxy: platform == 'android',
      )) as Map<String, dynamic>;
      if (platform == 'android') addDnsHijack(cfg, 'tun');
      final proxies = (cfg['outbounds'] as List).cast<Map>().where(
          (outbound) => (outbound['tag'] as String).startsWith(kAutoPrefix));
      expect(proxies, hasLength(links.length));
      final socks =
          proxies.firstWhere((outbound) => outbound['protocol'] == 'socks');
      expect(socks['settings']['user'], 'user');
      expect(socks['settings']['pass'], 'pass');
      if (dir != null) {
        File('$dir/auto.$platform.json')
          ..createSync(recursive: true)
          ..writeAsStringSync(jsonEncode(cfg));
      }
    });
  }
}
