// Оценка серверов и выбор лучшего (P2-4, P2-5).
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/server_score.dart';

ServerProfile _s(String id, {int? ping}) => ServerProfile(
    id: id, link: 'vless://x@$id:443', name: id, protocol: 'VLESS', host: id, port: 443)
  ..ping = ping;

void main() {
  test('сервер с потерями проигрывает чуть более медленному стабильному', () {
    final book = ServerStatsBook();
    final fast = _s('fast'), steady = _s('steady');
    for (final v in [40, -1, 45, -1, 42, -1, 41]) {
      book.of(fast.aliasKey).addLatency(v);
    }
    // Последний замер «fast» удачный, но 3 из 7 — без ответа.
    book.of(fast.aliasKey).addLatency(43);
    for (final v in [60, 62, 61, 63, 60, 62, 61, 60]) {
      book.of(steady.aliasKey).addLatency(v);
    }
    final best = pickBest([fast, steady], book, PickProfile.balanced)!;
    expect(best.$1.id, 'steady');
    expect(best.$2.notes.join(' '), contains('медиана'));
  });

  test('не ответивший на последний замер не выбирается', () {
    final book = ServerStatsBook();
    final a = _s('a'), b = _s('b');
    book.of(a.aliasKey).addLatency(20);
    book.of(a.aliasKey).addLatency(-1);
    book.of(b.aliasKey).addLatency(300);
    expect(scoreServer(a, book.byKey[a.aliasKey], PickProfile.gaming).total, 0);
    expect(pickBest([a, b], book, PickProfile.gaming)!.$1.id, 'b');
  });

  test('профили меняют выбор: игры — задержка, видео — скорость', () {
    final book = ServerStatsBook();
    final near = _s('near'), wide = _s('wide');
    for (var i = 0; i < 5; i++) {
      book.of(near.aliasKey).addLatency(30);
      book.of(wide.aliasKey).addLatency(160);
    }
    book.of(near.aliasKey).mbps = 8;
    book.of(wide.aliasKey).mbps = 200;
    expect(pickBest([near, wide], book, PickProfile.gaming)!.$1.id, 'near');
    expect(pickBest([near, wide], book, PickProfile.streaming)!.$1.id, 'wide');
  });

  test('«Только избранные» выбирает среди избранного', () {
    final book = ServerStatsBook();
    final a = _s('a', ping: 30), b = _s('b', ping: 200);
    expect(pickBest([a, b], book, PickProfile.privacy, favorites: {b.favKey})!.$1.id, 'b');
  });

  test('обрывы снижают стабильность', () {
    final book = ServerStatsBook();
    final s = _s('s', ping: 50);
    final good = scoreServer(s, book.of(s.aliasKey)..connOk = 10, PickProfile.stability);
    book.of(s.aliasKey).drops = 8;
    final bad = scoreServer(s, book.byKey[s.aliasKey], PickProfile.stability);
    expect(bad.total, lessThan(good.total));
  });

  test('история хранится 30 дней и переживает сохранение', () {
    final book = ServerStatsBook();
    final now = DateTime(2026, 12, 10);
    book.of('a:1').addLatency(50, now: now);
    book.of('b:1').addLatency(70, now: now.subtract(const Duration(days: 40)));
    final copy = ServerStatsBook()..decode(book.encode(), now: now);
    expect(copy.byKey.keys, ['a:1']);
    expect(copy.byKey['a:1']!.lat, [50]);
  });
}
