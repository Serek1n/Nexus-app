// Ошибки ядра — понятным языком (P2-2).
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/services/xray_errors.dart';

void main() {
  final cases = {
    'proxy/vless/outbound: failed to dial: dial tcp 1.2.3.4:443: connect: connection refused':
        'отказал',
    'transport/internet/tcp: dial tcp 1.2.3.4:443: i/o timeout': 'не отвечает',
    'REALITY: processed invalid connection': 'Reality',
    'tls: failed to verify certificate: x509: certificate has expired': 'Сертификат',
    'lookup nl.example.com: no such host': 'DNS',
    'failed to listen TCP on 10808 > listen tcp 127.0.0.1:10808: bind: address already in use':
        'Порт',
    'failed to load geosite: CATEGORY-ADS-ALL': 'базы',
    'proxy/vless/encoding: invalid request user id': 'ключ',
    'read: connection reset by peer': 'оборвал',
  };
  cases.forEach((line, word) {
    test(line, () {
      final e = explainXray(line);
      expect(e, isNotNull);
      expect(e, contains(word));
    });
  });

  test('незнакомая строка не получает выдуманного объяснения', () {
    expect(explainXray('app/dispatcher: default route for tcp:example.com:443'), isNull);
    expect(explainXray('geoffrey'), isNull);
  });

  test('берётся последняя узнанная ошибка', () {
    expect(
        explainXrayTail([
          'i/o timeout',
          'something unrelated',
          'connection refused',
        ]),
        contains('отказал'));
  });
}
