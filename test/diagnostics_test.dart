// Диагностика: качество канала и разбор проверки утечки DNS (P2-1).
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/services/diagnostics.dart';

void main() {
  test('потери, медиана и джиттер', () {
    final q = linkQuality([100, 120, 110, 130], 1);
    expect(q.lossPct, 20);
    expect(q.median, 120);
    expect(q.jitter, 17); // (20+10+20)/3
    expect(linkQuality([], 10).lossPct, 100);
  });

  test('DNS провайдера в России при выходе VPN в другой стране — утечка', () {
    final r = parseDnsLeak([
      {'ip': '5.6.7.8', 'country': 'NL', 'asn': 'Hetzner', 'type': 'ip'},
      {'ip': '1.2.3.4', 'country': 'RU', 'asn': 'Rostelecom', 'type': 'dns'},
    ]);
    expect(r.leak, isTrue);
    expect(r.resolvers.single, contains('Rostelecom'));
  });

  test('DNS Cloudflare рядом с сервером — утечки нет', () {
    final r = parseDnsLeak([
      {'ip': '5.6.7.8', 'country': 'NL', 'asn': 'Hetzner', 'type': 'ip'},
      {'ip': '172.68.1.1', 'country': 'NL', 'asn': 'Cloudflare', 'type': 'dns'},
      {'type': 'conclusion', 'ip': 'DNS is not leaking.'},
    ]);
    expect(r.leak, isFalse);
  });

  test('сервер VPN в России — российский DNS не считается утечкой', () {
    final r = parseDnsLeak([
      {'ip': '5.6.7.8', 'country': 'RU', 'type': 'ip'},
      {'ip': '1.2.3.4', 'country': 'RU', 'type': 'dns'},
    ]);
    expect(r.leak, isFalse);
  });
}
