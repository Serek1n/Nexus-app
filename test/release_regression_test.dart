import 'dart:io';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/l10n.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/app_updater.dart';
import 'package:nexus/services/net_probe.dart';
import 'package:nexus/ui/connect_button.dart';

class _ProbeClient extends Fake implements HttpClient {
  _ProbeClient(this.statusByHost, this.requests);

  final Map<String, int> statusByHost;
  final List<String> requests;

  @override
  set findProxy(String Function(Uri)? value) {
    expect(value!(Uri.https(NetProbe.delayHosts.first)), 'PROXY 127.0.0.1:42');
  }

  @override
  set connectionTimeout(Duration? value) {}

  @override
  set userAgent(String? value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests.add(url.host);
    return _ProbeRequest(statusByHost[url.host] ?? 500);
  }

  @override
  void close({bool force = false}) {}
}

class _ProbeRequest extends Fake implements HttpClientRequest {
  _ProbeRequest(this.status);

  final int status;

  @override
  set followRedirects(bool value) => expect(value, isFalse);

  @override
  Future<HttpClientResponse> close() async => _ProbeResponse(status);
}

class _ProbeResponse extends Fake implements HttpClientResponse {
  _ProbeResponse(this.statusCode);

  @override
  final int statusCode;

  @override
  Future<T> drain<T>([T? futureValue]) => Future<T>.value(futureValue);
}

void main() {
  test('Windows updater recognizes Inno installations in any directory',
      () async {
    final parent = await Directory.systemTemp.createTemp('nexus-install-');
    addTearDown(() => parent.delete(recursive: true));
    for (final name in ['Program Files', 'Custom Directory', 'Portable']) {
      final dir = await Directory('${parent.path}/$name').create();
      await File('${dir.path}/nexus.exe').create();
      if (name != 'Portable') {
        await File('${dir.path}/unins001.exe').create();
        await File('${dir.path}/unins001.dat').create();
      }
      expect(await AppUpdater.hasWindowsUninstaller(dir), name != 'Portable');
    }
  });

  test('delay uses fallback over the same proxy after primary failure',
      () async {
    final requests = <String>[];
    final result = await HttpOverrides.runZoned(
      () => NetProbe.proxyDelay('127.0.0.1:42', warm: true),
      createHttpClient: (_) => _ProbeClient({
        NetProbe.delayHosts.first: 403,
        NetProbe.delayHosts.last: 204,
      }, requests),
    );
    expect(result, greaterThan(0));
    expect(requests, [
      NetProbe.delayHosts.first,
      NetProbe.delayHosts.last,
      NetProbe.delayHosts.last
    ]);
  });

  test('delay rejects login pages and errors from both endpoints', () async {
    final result = await HttpOverrides.runZoned(
      () => NetProbe.proxyDelay('127.0.0.1:42'),
      createHttpClient: (_) =>
          _ProbeClient({NetProbe.delayHosts.first: 200}, []),
    );
    expect(result, -1);
  });

  testWidgets('connection exposes one enabled accessible action',
      (tester) async {
    var taps = 0;
    Future<void> show(ConnState state) => tester.pumpWidget(MaterialApp(
          home: ConnectButton(state: state, onTap: () => taps++),
        ));

    await show(ConnState.disconnected);
    final connect = find.bySemanticsLabel(tr('Подключить'));
    final node = tester.getSemantics(connect);
    final action = node.getSemanticsData();
    expect(action.flagsCollection.isEnabled, Tristate.isTrue);
    expect(action.hasAction(SemanticsAction.tap), isTrue);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    expect(taps, 1);

    await show(ConnState.disconnecting);
    final waiting =
        tester.getSemantics(find.bySemanticsLabel(tr('Отключение…')));
    expect(
        waiting.getSemanticsData().flagsCollection.isEnabled, Tristate.isFalse);
    expect(waiting.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
  });
}
