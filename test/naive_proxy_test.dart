import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/core/naive_bridge.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/config_builder.dart';
import 'package:nexus/services/naive_profile.dart';
import 'package:nexus/services/subscription_service.dart';
import 'package:nexus/services/support_report.dart';

const _https =
    'naive+https://user:p%40ss%2Cword@example.com:8443#Naive%20HTTPS';
const _quic = 'naive+quic://login:password@[2001:db8::1]:443#Naive%20QUIC';

Map<String, dynamic> _config(String link, {bool desktop = true}) => jsonDecode(
      buildXrayConfig(profileFromLink(link)!,
          routing: RoutingMode.smart, desktop: desktop),
    ) as Map<String, dynamic>;

void main() {
  test('imports HTTPS and QUIC links from plain and base64 subscriptions', () {
    final encoded = base64.encode(utf8.encode('$_https\n$_quic'));
    expect(extractLinks(encoded), [_https, _quic]);
    final https = profileFromLink(_https)!;
    expect((https.name, https.protocol, https.host, https.port),
        ('Naive HTTPS', 'NaiveProxy', 'example.com', 8443));
    final endpoint = parseNaiveLink(_https)!.endpoint.toString();
    expect(endpoint, 'https://user:p%40ss%2Cword@example.com:8443');
    expect(parseNaiveLink(_quic)!.endpoint.scheme, 'quic');
    expect(profileFromLink(_quic)!.host, '2001:db8::1');
    expect(profileFromLink('naive://example.com')!.port, 443);
  });

  test('rejects invalid endpoints and options that are not supported', () {
    for (final link in [
      'naive+http://example.com',
      'naive+https://example.com:0',
      'naive+https://example.com:65536',
      'naive+https://user@example.com',
      'naive+https://example.com/private',
      'naive+quic://example.com?insecure=true',
    ]) {
      expect(profileFromLink(link), isNull, reason: link);
    }
    expect(() => _config(_https, desktop: false), throwsException);
  });

  test('imports basic NaiveProxy sing-box JSON and keeps credentials private',
      () {
    final json = jsonEncode({
      'outbounds': [
        {
          'type': 'naive',
          'server': 'example.com',
          'server_port': 443,
          'tag': 'Test',
          'username': 'name',
          'password': 'p@ss:word',
          'quic': true,
          'tls': {'enabled': true, 'server_name': 'example.com'},
        },
      ],
    });
    final link = extractLinks(json).single;
    expect(link, 'naive+quic://name:p%40ss%3Aword@example.com:443#Test');
    expect(redactSecrets('$link $_https'), '<ключ скрыт> <ключ скрыт>');
    expect(NaiveBridge.outbounds(_config(link)).single['tag'], 'proxy');
  });

  final binary = Platform.environment['NEXUS_NAIVE_TEST_EXE'];
  test('starts the official NaiveProxy binary and rewrites outbounds for Xray',
      skip: binary == null
          ? 'Set NEXUS_NAIVE_TEST_EXE for the desktop integration test'
          : false, () async {
    final smokeLink = Platform.environment['NEXUS_NAIVE_SMOKE_LINK'];
    final cfg = smokeLink == null
        ? jsonDecode(buildAutoConfig(
            [
              profileFromLink('naive+https://127.0.0.1:9#HTTPS')!,
              profileFromLink('naive+quic://127.0.0.1:9#QUIC')!,
            ],
            routing: RoutingMode.global,
            desktop: true,
          )) as Map<String, dynamic>
        : _config(smokeLink);

    final dir = await Directory.systemTemp.createTemp('nexus-naive-test-');
    addTearDown(() => dir.delete(recursive: true));
    Future<int> freePort() async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = s.port;
      await s.close();
      return port;
    }

    Future<bool> portOpen(int port) async {
      try {
        final s = await Socket.connect(InternetAddress.loopbackIPv4, port,
            timeout: const Duration(milliseconds: 150));
        s.destroy();
        return true;
      } on SocketException {
        return false;
      }
    }

    final outbounds = NaiveBridge.outbounds(cfg);
    final process = await NaiveBridge.attach(outbounds,
        executable: binary!,
        dataDirectory: dir,
        freePort: freePort,
        portOpen: portOpen);
    addTearDown(() async {
      process.kill();
      await process.exitCode;
    });
    expect(outbounds, hasLength(smokeLink == null ? 2 : 1));
    expect(NaiveBridge.outbounds(cfg), isEmpty);
    for (final outbound in outbounds) {
      expect(outbound['protocol'], 'socks');
      final settings = outbound['settings'] as Map;
      expect(settings['address'], '127.0.0.1');
      expect(settings['user'], isNotEmpty);
      expect(settings['pass'], isNotEmpty);
      expect(await portOpen(settings['port'] as int), isTrue);
    }

    final generated = Platform.environment['XRAY_CONFIG_DIR'];
    if (generated != null) {
      final config = File('$generated/naive-auto.desktop.json');
      await config.create(recursive: true);
      await config.writeAsString(jsonEncode(cfg));
    }

    final xray = Platform.environment['NEXUS_XRAY_TEST_EXE'];
    if (xray != null) {
      final smokePort = smokeLink == null ? null : await freePort();
      if (smokePort != null) {
        final http = (cfg['inbounds'] as List)
            .cast<Map>()
            .firstWhere((inbound) => inbound['tag'] == 'http-in');
        http['port'] = smokePort;
        // The entire fixture runs on loopback. Force this test request through
        // the first outbound rather than the app's local-network bypass.
        cfg['routing'] = {'rules': []};
      }
      final config = File('${dir.path}/xray.json');
      await config.writeAsString(jsonEncode(cfg));
      final result =
          await Process.run(xray, ['run', '-test', '-c', config.path]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');

      if (smokePort != null) {
        final forwarder = await Process.start(xray, ['run', '-c', config.path]);
        addTearDown(() async {
          forwarder.kill();
          await forwarder.exitCode;
        });
        for (var attempt = 0; attempt < 30; attempt++) {
          if (await portOpen(smokePort)) break;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        final client = HttpClient()
          ..findProxy = ((_) => 'PROXY 127.0.0.1:$smokePort')
          ..connectionTimeout = const Duration(seconds: 5);
        try {
          final url = Uri.parse(Platform.environment['NEXUS_NAIVE_SMOKE_URL']!);
          final request = await client.getUrl(url);
          final response =
              await request.close().timeout(const Duration(seconds: 12));
          expect(response.statusCode, 200);
          expect(await utf8.decoder.bind(response).join(), 'nexus-naive-ok');
        } finally {
          client.close(force: true);
        }
      }
    }
  });
}
