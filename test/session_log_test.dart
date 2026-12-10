// Журнал сессий и причины разрывов (P3-1).
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/services/session_log.dart';

void main() {
  test('сессия: сервер, трафик, причина, средняя задержка', () {
    final log = SessionLog();
    final t0 = DateTime(2026, 12, 10, 12);
    log.begin('Нидерланды', now: t0);
    log.notePing(100);
    log.notePing(140);
    final s = log.end(EndReason.server, down: 1000, up: 50, now: t0.add(const Duration(minutes: 30)))!;
    expect(s.avgPing, 120);
    expect(s.length.inMinutes, 30);
    expect(log.reasons(t0)[EndReason.server], 1);
  });

  test('сессии короче 5 секунд не записываются', () {
    final log = SessionLog();
    final t0 = DateTime(2026, 12, 10);
    log.begin('x', now: t0);
    expect(log.end(EndReason.user, down: 0, up: 0, now: t0.add(const Duration(seconds: 2))), isNull);
    expect(log.sessions, isEmpty);
  });

  test('серверы: суммы и порядок; хранение и старые записи', () {
    final log = SessionLog();
    var t = DateTime(2026, 12, 1);
    for (final (name, bytes) in [('A', 100), ('B', 500), ('A', 300)]) {
      log.begin(name, now: t);
      t = t.add(const Duration(hours: 1));
      log.end(EndReason.user, down: bytes, up: 0, now: t);
    }
    final s = log.servers(DateTime(2026, 11, 1));
    expect(s.first.$1, 'B');
    expect(s.last.$2, 400);
    final copy = SessionLog()..decode(log.encode());
    expect(copy.sessions.length, 3);
    // Через 100 дней старые сессии уходят.
    log.begin('C', now: DateTime(2027, 3, 15));
    log.end(EndReason.user, down: 1, up: 1, now: DateTime(2027, 3, 15, 1));
    expect(log.sessions.map((e) => e.server), ['C']);
  });
}
