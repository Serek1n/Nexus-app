import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../l10n.dart';
import '../models.dart';
import 'net_probe.dart';

/// Одна проверка: название, результат (null — пропущена) и подробности.
class DiagItem {
  DiagItem(this.id, this.title, {this.ok, this.detail = ''});

  /// net, dns, ru, sub, server, site, ip — для советов на экране.
  final String id;
  final String title;
  bool? ok;
  String detail;

  @override
  String toString() =>
      '${ok == null ? '–' : ok! ? '✓' : '✕'} $title${detail.isEmpty ? '' : ' — $detail'}';
}

/// Проверка связи по шагам: интернет → DNS → сервер подписки → сервер VPN →
/// сайты через VPN → IP выхода. По результату видно, где именно беда.
class Diagnostics {
  static Future<int?> _tcp(String host, int port,
      {Duration timeout = const Duration(seconds: 5)}) async {
    final sw = Stopwatch()..start();
    try {
      final s = await Socket.connect(host, port, timeout: timeout);
      s.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }

  /// HTTPS-запрос; через [proxy], если задан. Ответ сервера с любым кодом,
  /// кроме 5xx, — сайт доступен. Возвращает мс или null.
  static Future<int?> _https(String url, {String? proxy}) async {
    final c = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = 'Mozilla/5.0 Nexus';
    c.findProxy = (_) => proxy == null ? 'DIRECT' : 'PROXY $proxy';
    final sw = Stopwatch()..start();
    try {
      final req =
          await c.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 10));
      await res.drain<void>().timeout(const Duration(seconds: 5),
          onTimeout: () {});
      return res.statusCode < 500 ? sw.elapsedMilliseconds : null;
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
  }

  static String _ms(int? v) => v == null ? '' : tr('{0} мс', [v]);

  /// Запускает все проверки; [onUpdate] вызывается после каждой.
  static Future<List<DiagItem>> run({
    required ServerProfile? server,
    required Subscription? subscription,
    required String? proxy,
    required void Function(List<DiagItem>) onUpdate,
    bool tunnel = false,
    bool? killSwitch,
    bool leaks = false,
  }) async {
    final items = <DiagItem>[];
    Future<void> step(DiagItem it, Future<void> Function() f) async {
      items.add(it);
      onUpdate(items);
      try {
        await f();
      } catch (e) {
        it.ok = false;
        it.detail = '$e';
      }
      onUpdate(items);
    }

    // 1. Есть ли интернет вообще.
    await step(DiagItem('net', tr('Интернет')), () async {
      final a = await _tcp('1.1.1.1', 443);
      final b = a ?? await _tcp('77.88.8.8', 443);
      items.last
        ..ok = b != null
        ..detail = b != null ? _ms(b) : tr('нет соединения — проверьте Wi-Fi или мобильные данные');
    });

    // 2. Работает ли DNS.
    await step(DiagItem('dns', 'DNS'), () async {
      try {
        final r = await InternetAddress.lookup('ya.ru')
            .timeout(const Duration(seconds: 5));
        items.last
          ..ok = r.isNotEmpty
          ..detail = r.isNotEmpty ? '' : tr('имена сайтов не находятся');
      } catch (_) {
        items.last
          ..ok = false
          ..detail = tr('имена сайтов не находятся');
      }
    });

    // 3. Российские сайты напрямую.
    await step(DiagItem('ru', tr('Российские сайты напрямую')), () async {
      final v = await _https('https://www.gosuslugi.ru/');
      items.last
        ..ok = v != null
        ..detail = v != null ? _ms(v) : tr('Госуслуги не открываются');
    });

    // 4. Сервер подписки.
    final su = subscription == null ? null : Uri.tryParse(subscription.url);
    if (su != null && su.host.isNotEmpty) {
      await step(DiagItem('sub', tr('Сервер подписки')), () async {
        final v = await _tcp(su.host, su.hasPort ? su.port : (su.scheme == 'https' ? 443 : 80));
        items.last
          ..ok = v != null
          ..detail = v != null
              ? '${su.host} · ${_ms(v)}'
              : tr('{0} недоступен — возможно, его блокирует провайдер', [su.host]);
      });
    }

    // 5. Сервер VPN (для TCP-протоколов; UDP проверяется подключением).
    if (server != null) {
      final udp = server.protocol == 'Hysteria2' || server.protocol == 'WireGuard';
      await step(DiagItem('server', tr('Сервер «{0}»', [server.cleanName])), () async {
        if (udp) {
          items.last
            ..ok = null
            ..detail = tr('{0} работает по UDP — проверяется подключением', [server.protocol]);
          return;
        }
        final v = await _tcp(server.host, server.port);
        items.last
          ..ok = v != null
          ..detail = v != null
              // Открытый порт ещё не значит, что провайдер пропустит
              // само соединение — это проверяют «Сайты через VPN».
              ? tr('{0}:{1} · порт открыт · {2}', [server.host, server.port, _ms(v)])
              : tr('{0}:{1} не отвечает — сервер выключен или заблокирован', [server.host, server.port]);
      });
    }

    // 6. Сайты через VPN — только при подключении.
    if (proxy == null) {
      items.add(DiagItem('site', tr('Сайты через VPN'),
          detail: tr('подключитесь, чтобы проверить')));
      onUpdate(items);
    } else {
      // Качество канала: 10 коротких запросов через VPN — потери и
      // разброс задержки (джиттер). ~10 КБ трафика.
      await step(DiagItem('quality', tr('Качество канала')), () async {
        final times = <int>[];
        var lost = 0;
        for (var i = 0; i < 10; i++) {
          final v = await _https('https://www.gstatic.com/generate_204', proxy: proxy);
          if (v == null) {
            lost++;
          } else {
            times.add(v);
          }
        }
        final q = linkQuality(times, lost);
        items.last
          ..ok = q.lossPct <= 10
          ..detail = times.isEmpty
              ? tr('ни один запрос не прошёл')
              : tr('потери {0}% · медиана {1} мс · джиттер {2} мс',
                  [q.lossPct, q.median, q.jitter]);
      });
      for (final (name, url) in const [
        ('Google', 'https://www.gstatic.com/generate_204'),
        ('YouTube', 'https://www.youtube.com/generate_204'),
        ('Instagram', 'https://www.instagram.com/'),
        ('Telegram', 'https://telegram.org/'),
        ('Discord', 'https://discord.com/api/v9/gateway'),
        ('ChatGPT', 'https://chatgpt.com/'),
        ('WhatsApp', 'https://web.whatsapp.com/'),
      ]) {
        await step(DiagItem('site', tr('{0} через VPN', [name])), () async {
          final v = await _https(url, proxy: proxy);
          items.last
            ..ok = v != null
            ..detail = v != null ? _ms(v) : tr('не открывается');
        });
      }
      await step(DiagItem('ip', tr('IP для сайтов')), () async {
        final e = await NetProbe.exitInfo(proxy);
        items.last
          // Российский IP — норма только для сервера в России.
          ..ok = e != null && (e.country != 'RU' || server?.countryCode == 'ru')
          ..detail = e == null
              ? tr('не удалось узнать')
              : '${e.ip}${e.country.isEmpty ? '' : ' · ${e.country}'}'
                  '${e.country == 'RU' && server?.countryCode != 'ru' ? tr(' — трафик идёт мимо VPN') : ''}';
      });
    }

    if (killSwitch != null) {
      await step(DiagItem('ks', 'Kill switch'), () async {
        items.last
          ..ok = killSwitch ? true : null
          ..detail = killSwitch
              ? tr('правила брандмауэра установлены: трафик мимо туннеля запрещён')
              : tr('выключен — при обрыве VPN трафик пойдёт напрямую');
      });
    }

    if (leaks) {
      await step(DiagItem('dnsleak', tr('Утечка DNS')), () async {
        if (Platform.isAndroid) {
          items.last
            ..ok = null
            ..detail = tr('Nexus на Android сам работает мимо VPN, поэтому DNS других приложений изнутри не проверить. Откройте dnsleaktest.com в браузере при включённом VPN');
          return;
        }
        if (!tunnel) {
          items.last
            ..ok = null
            ..detail = tr('Режим прокси: программы без поддержки прокси спрашивают DNS у провайдера — так устроен этот режим. Полная защита — в режиме TUN');
          return;
        }
        final r = await dnsLeakTest();
        if (r == null) {
          items.last
            ..ok = null
            ..detail = tr('сервис проверки (bash.ws) недоступен');
          return;
        }
        items.last
          ..ok = !r.leak
          ..detail = r.leak
              ? tr('DNS-запросы видит провайдер: {0}', [r.resolvers.join(', ')])
              : tr('DNS через VPN: {0}', [r.resolvers.join(', ')]);
      });
      if (tunnel && !Platform.isAndroid) {
        await step(DiagItem('ipv6', tr('Утечка IPv6')), () async {
          final v6 = await _ipv6Reachable();
          items.last
            ..ok = v6 == null
            ..detail = v6 == null
                ? tr('IPv6 мимо VPN не выходит')
                : tr('сайты доступны по IPv6 мимо VPN ({0}) — включите kill switch', [v6]);
        });
      }
    }
    return items;
  }

  /// Есть ли выход в IPv6 мимо туннеля: адрес IPv6 сайта, ответившего
  /// напрямую, или null. Ядро Nexus отдаёт программам только IPv4-адреса,
  /// поэтому IPv6, ответивший здесь, идёт мимо VPN.
  static Future<String?> _ipv6Reachable() async {
    try {
      final a = await InternetAddress.lookup('ipv6.google.com', type: InternetAddressType.IPv6)
          .timeout(const Duration(seconds: 4));
      if (a.isEmpty) return null;
      final s = await Socket.connect(a.first, 443, timeout: const Duration(seconds: 4));
      final local = s.address.address;
      s.destroy();
      return local;
    } catch (_) {
      return null;
    }
  }

  /// Проверка утечки DNS через bash.ws: системный резолвер спрашивает
  /// уникальные имена, сервис сообщает, чьи DNS-серверы пришли за ними.
  /// null — сервис недоступен.
  static Future<({bool leak, List<String> resolvers})?> dnsLeakTest() async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      Future<String> get(String url) async {
        final req = await c.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
        final res = await req.close().timeout(const Duration(seconds: 10));
        return (await res.transform(const SystemEncoding().decoder).join())
            .trim();
      }

      final id = await get('https://bash.ws/id');
      if (!RegExp(r'^\d{1,12}$').hasMatch(id)) return null;
      for (var i = 1; i <= 6; i++) {
        try {
          await InternetAddress.lookup('$i.$id.bash.ws')
              .timeout(const Duration(seconds: 3));
        } catch (_) {}
      }
      final j = jsonDecode(await get('https://bash.ws/dnsleak/test/$id?json'));
      if (j is! List) return null;
      return parseDnsLeak(j);
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
  }
}

/// Потери и разброс задержки по [times] (мс успешных запросов) и [lost].
({int lossPct, int median, int jitter}) linkQuality(List<int> times, int lost) {
  final n = times.length + lost;
  final loss = n == 0 ? 0 : (lost * 100 / n).round();
  if (times.isEmpty) return (lossPct: loss, median: 0, jitter: 0);
  final t = [...times]..sort();
  final median = t[t.length ~/ 2];
  // Джиттер — среднее изменение задержки между соседними запросами.
  var sum = 0;
  for (var i = 1; i < times.length; i++) {
    sum += (times[i] - times[i - 1]).abs();
  }
  final jitter = times.length > 1 ? (sum / (times.length - 1)).round() : 0;
  return (lossPct: loss, median: median, jitter: jitter);
}

/// Ответ bash.ws → есть ли утечка и список резолверов. Утечка — DNS-сервер
/// в той же стране, что и провайдер пользователя (Россия), когда выход VPN
/// в другой стране.
({bool leak, List<String> resolvers}) parseDnsLeak(List<dynamic> j) {
  String? exitCc;
  final dns = <(String, String)>[];
  for (final e in j.whereType<Map>()) {
    final cc = '${e['country'] ?? ''}'.toUpperCase();
    final name = '${e['asn'] ?? e['ip'] ?? ''}'.trim();
    if (e['type'] == 'ip') exitCc = cc;
    if (e['type'] == 'dns') dns.add((name.isEmpty ? '${e['ip']}' : name, cc));
  }
  final leak = dns.any((d) => d.$2 == 'RU') && exitCc != null && exitCc != 'RU';
  return (
    leak: leak,
    resolvers: [for (final d in dns.take(4)) d.$2.isEmpty ? d.$1 : '${d.$1} (${d.$2})'],
  );
}
