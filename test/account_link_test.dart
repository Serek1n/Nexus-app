// «Войти через Discord / Telegram»: протокол с ботом (device_link.py).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/services/account_link.dart';

void main() {
  late HttpServer srv;
  late String api;
  var confirmed = false;
  var subUrl = 'https://bot.example/sub/tokenA';
  var revoked = false;

  setUp(() async {
    confirmed = false;
    revoked = false;
    srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    api = 'http://127.0.0.1:${srv.port}';
    srv.listen((r) async {
      final body = await utf8.decodeStream(r);
      final j = body.isEmpty ? {} : jsonDecode(body) as Map;
      Object? out;
      var code = 200;
      switch (r.uri.path) {
        case '/api/link/start':
          out = {
            'code': '123456', 'poll': 'P', 'expires_in': 600, 'interval': 3,
            'open_url': 'https://discord.com/app', 'device': j['device'],
          };
        case '/api/link/poll':
          if (j['poll'] != 'P') {
            code = 404;
            out = {'status': 'expired'};
          } else {
            out = confirmed
                ? {
                    'status': 'ok', 'token': 'T', 'sub_url': subUrl,
                    'account': 'nick', 'name': 'NEXUS VPN', 'api': 'https://bot.example:8444/',
                  }
                : {'status': 'pending'};
          }
        case '/api/link/sync':
          if (revoked || r.headers.value('authorization') != 'Bearer T') {
            code = 401;
            out = {'error': 'unlinked'};
          } else {
            out = {'active': true, 'sub_url': subUrl, 'account': 'nick'};
          }
        default:
          code = 404;
      }
      r.response
        ..statusCode = code
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(out ?? {}));
      await r.response.close();
    });
  });

  tearDown(() => srv.close(force: true));

  test('код, ожидание, подтверждение', () async {
    final s = await AccountLink.start(api);
    expect(s.code, '123456');
    expect(s.openUrl, 'https://discord.com/app');
    expect(await AccountLink.poll(api, s), isNull);
    confirmed = true;
    final r = (await AccountLink.poll(api, s))!;
    expect(r.token, 'T');
    expect(r.subUrl, subUrl);
    expect(r.account, 'nick');
    // Адрес бота из ответа — без хвостового «/».
    expect(r.api, 'https://bot.example:8444');
  });

  test('истёкший код', () async {
    final s = LinkStart(
        code: '1', poll: 'other', until: DateTime.now(), interval: const Duration(seconds: 3));
    expect(() => AccountLink.poll(api, s), throwsA(isA<LinkExpired>()));
  });

  test('синхронизация: новая ссылка и отключение', () async {
    subUrl = 'https://bot.example/sub/tokenB';
    final y = await AccountLink.sync(api, 'T');
    expect(y.active, isTrue);
    expect(y.subUrl, 'https://bot.example/sub/tokenB');
    revoked = true;
    expect(() => AccountLink.sync(api, 'T'), throwsA(isA<LinkRevoked>()));
  });

  test('опасная ссылка подписки не принимается', () async {
    subUrl = 'file:///etc/passwd';
    confirmed = true;
    final s = await AccountLink.start(api);
    expect(() => AccountLink.poll(api, s), throwsException);
  });
}
