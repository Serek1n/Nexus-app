// Порядок операций с ядром и отмена подключения (NET-11).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/state/connection_guard.dart';

void main() {
  test('«Отключить» во время подключения делает попытку устаревшей', () {
    final g = ConnectionGuard();
    final gen = g.beginConnect();
    expect(g.isCurrent(gen), isTrue);
    g.userDisconnect();
    expect(g.isCurrent(gen), isFalse);
    expect(g.wantConnected, isFalse);
  });

  test('новая попытка вытесняет старую', () {
    final g = ConnectionGuard();
    final a = g.beginConnect();
    final b = g.beginConnect();
    expect(g.isCurrent(a), isFalse);
    expect(g.isCurrent(b), isTrue);
  });

  test('запоздавшее «подключено» после «Отключить» не принимается', () {
    var now = DateTime(2026, 12, 10, 12);
    final g = ConnectionGuard(now: () => now);
    g.beginConnect();
    g.userDisconnect();
    now = now.add(const Duration(seconds: 5));
    expect(g.adoptExternal(), isFalse);
    expect(g.wantConnected, isFalse);
    // Через минуту это уже включение из плитки или виджета.
    now = now.add(const Duration(minutes: 1));
    expect(g.adoptExternal(), isTrue);
    expect(g.wantConnected, isTrue);
  });

  test('VPN из плитки без прошлого «Отключить» принимается', () {
    final g = ConnectionGuard();
    expect(g.adoptExternal(), isTrue);
    expect(g.wantConnected, isTrue);
  });

  test('операции с ядром идут строго по очереди, ошибка не ломает очередь', () async {
    final g = ConnectionGuard();
    final log = <String>[];
    final slow = Completer<void>();
    final f1 = g.serial(() async {
      log.add('connect:start');
      await slow.future;
      log.add('connect:end');
    });
    final f2 = g.serial(() async => log.add('disconnect'));
    final f3 = g.serial<void>(() async => throw Exception('сбой'));
    final f4 = g.serial(() async => log.add('connect2'));
    await Future<void>.delayed(Duration.zero);
    expect(log, ['connect:start']);
    slow.complete();
    await f1;
    await f2;
    await expectLater(f3, throwsException);
    await f4;
    expect(log, ['connect:start', 'connect:end', 'disconnect', 'connect2']);
  });
}
