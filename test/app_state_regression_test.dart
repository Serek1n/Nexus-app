import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nexus/core/vpn_core.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/subscription_service.dart';
import 'package:nexus/state/app_state.dart';

const _link =
    'vless://11111111-2222-3333-4444-555555555555@example.com:443?security=none';

class _PingCore extends VpnCore {
  final delays = <String, Completer<int>>{};

  @override
  Future<Map<String, int>?> pingBatch(
    List<ServerProfile> servers,
    String Function(ServerProfile) config,
  ) async =>
      throw StateError('Batch unavailable');

  @override
  Future<int> ping(ServerProfile server, String config) =>
      delays.putIfAbsent(server.id, () => Completer<int>()).future;

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('bulk ping shares completion and counts completed measurements',
      () async {
    final core = _PingCore();
    final app = AppState.withCore(core);
    addTearDown(app.dispose);
    for (final name in ['A', 'B', 'C']) {
      app.servers.add(profileFromLink('$_link#$name')!);
    }

    final first = app.pingAll();
    expect(app.pingAll(), same(first));
    await Future<void>.delayed(Duration.zero);
    expect(core.delays, hasLength(3));
    expect(app.pingProgress, (0, 3));

    core.delays[app.servers.first.id]!.complete(20);
    await Future<void>.delayed(Duration.zero);
    expect(app.pingProgress, (1, 3));
    expect(app.pinging, hasLength(2));

    for (final delay in core.delays.values.where((d) => !d.isCompleted)) {
      delay.complete(30);
    }
    await first;
    expect(app.pingProgress, isNull);
    expect(app.pinging, isEmpty);
    expect(app.pingingAll, isFalse);
  });

  test('late refresh cannot resurrect a removed subscription', () async {
    final app = AppState.withCore(_PingCore());
    addTearDown(app.dispose);
    final sub = Subscription(
      id: 'sub',
      url: 'https://example.com/sub',
      title: 'Test',
    );
    app.subscriptions.add(sub);
    final requested = Completer<void>();
    final response = Completer<http.Response>();
    final refresh = http.runWithClient(
      () => app.refresh(sub),
      () => MockClient((_) {
        requested.complete();
        return response.future;
      }),
    );

    await requested.future;
    app.subscriptions.remove(sub);
    response.complete(http.Response('$_link#Server', 200));
    await refresh;
    expect(app.servers, isEmpty);
    expect(app.refreshing, isEmpty);
  });
}
