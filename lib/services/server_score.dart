import 'dart:convert';
import 'dart:math' as math;

import '../l10n.dart';
import '../models.dart';

/// Как выбирать сервер: веса составляющих оценки (P2-4, P2-5).
enum PickProfile { balanced, gaming, streaming, stability, privacy }

extension PickProfileInfo on PickProfile {
  String get title => switch (this) {
        PickProfile.balanced => tr('Сбалансированный'),
        PickProfile.gaming => tr('Игры'),
        PickProfile.streaming => tr('Видео и загрузки'),
        PickProfile.stability => tr('Стабильность'),
        PickProfile.privacy => tr('Только избранные'),
      };

  String get hint => switch (this) {
        PickProfile.balanced => tr('Задержка, потери и стабильность поровну'),
        PickProfile.gaming => tr('Минимальная задержка и ровный пинг'),
        PickProfile.streaming => tr('Скорость и стабильность важнее задержки'),
        PickProfile.stability => tr('Меньше обрывов и потерь, даже ценой скорости'),
        PickProfile.privacy => tr('Выбор только среди серверов из «Избранного»'),
      };

  /// задержка, потери, джиттер, стабильность, скорость.
  ({double lat, double loss, double jitter, double stab, double speed}) get w =>
      switch (this) {
        PickProfile.gaming =>
          (lat: .45, loss: .20, jitter: .25, stab: .10, speed: 0),
        PickProfile.streaming =>
          (lat: .15, loss: .20, jitter: .05, stab: .25, speed: .35),
        PickProfile.stability =>
          (lat: .15, loss: .30, jitter: .15, stab: .40, speed: 0),
        _ => (lat: .35, loss: .25, jitter: .10, stab: .20, speed: .10),
      };

  static PickProfile parse(String? v) =>
      PickProfile.values.where((p) => p.name == v).firstOrNull ??
      PickProfile.balanced;
}

/// История сервера на устройстве: последние замеры и исходы подключений.
/// Только числа, без адресов в отчётах; ключ — host:port.
class ServerStats {
  ServerStats();

  /// Последние замеры задержки, мс (-1 — не ответил), до [keep] штук.
  final List<int> lat = [];
  int connOk = 0, connFail = 0, drops = 0;

  /// Последняя измеренная скорость (только из проверки, которую запустил
  /// пользователь), Мбит/с.
  double? mbps;
  int updated = 0;

  static const keep = 12;

  void addLatency(int ms, {DateTime? now}) {
    lat.add(ms <= 0 ? -1 : ms);
    if (lat.length > keep) lat.removeRange(0, lat.length - keep);
    updated = (now ?? DateTime.now()).millisecondsSinceEpoch;
  }

  Map<String, dynamic> toJson() => {
        'l': lat,
        'o': connOk,
        'f': connFail,
        'd': drops,
        if (mbps != null) 's': mbps,
        'u': updated,
      };

  static ServerStats fromJson(Map j) => ServerStats()
    ..lat.addAll(((j['l'] as List?) ?? const []).whereType<num>().map((e) => e.toInt()))
    ..connOk = (j['o'] as num?)?.toInt() ?? 0
    ..connFail = (j['f'] as num?)?.toInt() ?? 0
    ..drops = (j['d'] as num?)?.toInt() ?? 0
    ..mbps = (j['s'] as num?)?.toDouble()
    ..updated = (j['u'] as num?)?.toInt() ?? 0;
}

/// Все истории; хранятся строкой (SharedPreferences), не дольше 30 дней.
class ServerStatsBook {
  final Map<String, ServerStats> byKey = {};

  static const maxAge = Duration(days: 30);

  ServerStats of(String key) => byKey.putIfAbsent(key, ServerStats.new);

  String encode() => jsonEncode({for (final e in byKey.entries) e.key: e.value.toJson()});

  void decode(String? text, {DateTime? now}) {
    byKey.clear();
    if (text == null || text.isEmpty) return;
    try {
      final j = jsonDecode(text);
      if (j is! Map) return;
      final cut = (now ?? DateTime.now()).subtract(maxAge).millisecondsSinceEpoch;
      j.forEach((k, v) {
        if (v is Map) {
          final st = ServerStats.fromJson(v);
          if (st.updated >= cut) byKey['$k'] = st;
        }
      });
    } catch (_) {}
  }
}

/// Оценка сервера 0–100 и её составляющие — для «Почему этот?».
class ServerScore {
  ServerScore(this.total, this.parts, this.notes);
  final int total;

  /// Название составляющей → (оценка 0–100, вес 0–1).
  final Map<String, (int, double)> parts;

  /// Пояснения: «по 6 замерам», «нет замера скорости — среднее значение».
  final List<String> notes;
}

double _clamp(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0);

/// Оценка сервера [s] по истории [st] и профилю [p]. Сервер, который не
/// ответил на последний замер, получает 0.
ServerScore scoreServer(ServerProfile s, ServerStats? st, PickProfile p) {
  final notes = <String>[];
  final hist = [...?st?.lat];
  if (hist.isEmpty && s.ping != null) hist.add(s.ping! <= 0 ? -1 : s.ping!);
  final ok = hist.where((v) => v > 0).toList();
  final dead = hist.isNotEmpty && hist.last <= 0;

  // Задержка: медиана; 30 мс и меньше — 100, 500 и больше — 0.
  double lat = .5;
  if (ok.isNotEmpty) {
    final t = [...ok]..sort();
    final med = t[t.length ~/ 2];
    lat = _clamp(1 - (med - 30) / 470);
    notes.add(tr('задержка — медиана {0} мс по {1} замерам', [med, ok.length]));
  } else {
    notes.add(tr('задержка не измерялась'));
  }

  // Потери: доля неответивших замеров.
  final loss = hist.isEmpty ? .5 : _clamp(1 - (hist.length - ok.length) / hist.length);
  if (hist.length > 1) {
    notes.add(tr('ответил на {0} из {1} проверок', [ok.length, hist.length]));
  }

  // Джиттер: среднее изменение задержки между соседними замерами.
  double jitter = .5;
  if (ok.length > 1) {
    var sum = 0;
    for (var i = 1; i < ok.length; i++) {
      sum += (ok[i] - ok[i - 1]).abs();
    }
    final j = sum / (ok.length - 1);
    jitter = _clamp(1 - j / 150);
    notes.add(tr('разброс задержки ≈{0} мс', [j.round()]));
  }

  // Стабильность: удачные подключения и обрывы.
  double stab = .7;
  final tries = (st?.connOk ?? 0) + (st?.connFail ?? 0);
  if (tries > 0) {
    final rate = st!.connOk / tries;
    final dropRate = st.connOk == 0 ? 1.0 : math.min(1.0, st.drops / st.connOk);
    stab = _clamp(rate * (1 - dropRate * .7));
    notes.add(tr('подключений: {0} удачных, {1} неудачных, обрывов {2}',
        [st.connOk, st.connFail, st.drops]));
  } else {
    notes.add(tr('подключений ещё не было — стабильность средняя'));
  }

  // Скорость — только из проверки по кнопке; без неё — нейтрально.
  final mbps = st?.mbps ?? s.mbps;
  double speed = .5;
  if (mbps != null && mbps > 0) {
    speed = _clamp(mbps / 100);
    notes.add(tr('скорость {0} Мбит/с (последняя проверка)', [mbps.round()]));
  } else if (p.w.speed > 0) {
    notes.add(tr('скорость не проверялась — средняя оценка'));
  }

  final w = p.w;
  final parts = <String, (int, double)>{
    tr('Задержка'): ((lat * 100).round(), w.lat),
    tr('Потери'): ((loss * 100).round(), w.loss),
    tr('Ровность'): ((jitter * 100).round(), w.jitter),
    tr('Стабильность'): ((stab * 100).round(), w.stab),
    tr('Скорость'): ((speed * 100).round(), w.speed),
  };
  final total = dead
      ? 0
      : (lat * w.lat + loss * w.loss + jitter * w.jitter + stab * w.stab + speed * w.speed) *
          100;
  if (dead) notes.insert(0, tr('не ответил на последнюю проверку'));
  return ServerScore(total.round(), parts, notes);
}

/// Лучший сервер из [list] по профилю; «Только избранные» — среди
/// [favorites] (если там никого — среди всех). null — все мертвы.
(ServerProfile, ServerScore)? pickBest(
  List<ServerProfile> list,
  ServerStatsBook book,
  PickProfile p, {
  Set<String> favorites = const {},
}) {
  var pool = list;
  if (p == PickProfile.privacy && favorites.isNotEmpty) {
    final fav = list.where((s) => favorites.contains(s.favKey)).toList();
    if (fav.isNotEmpty) pool = fav;
  }
  (ServerProfile, ServerScore)? best;
  for (final s in pool) {
    final sc = scoreServer(s, book.byKey[s.aliasKey], p);
    if (sc.total <= 0) continue;
    if (best == null || sc.total > best.$2.total) best = (s, sc);
  }
  return best;
}
