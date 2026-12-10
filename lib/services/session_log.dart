import 'dart:convert';

import '../l10n.dart';

/// Почему закончилась сессия VPN.
enum EndReason { user, server, network, dropped, switched, system }

extension EndReasonText on EndReason {
  String get title => switch (this) {
        EndReason.user => tr('Отключили вы'),
        EndReason.server => tr('Сервер перестал отвечать'),
        EndReason.network => tr('Пропала или сменилась сеть'),
        EndReason.dropped => tr('Соединение оборвалось (ядро или система)'),
        EndReason.switched => tr('Смена сервера'),
        EndReason.system => tr('VPN забрало другое приложение'),
      };
}

/// Одна сессия: когда, через какой сервер, сколько трафика и почему
/// закончилась. Только числа и название сервера — без адресов и ключей.
class Session {
  Session({
    required this.start,
    required this.end,
    required this.server,
    required this.down,
    required this.up,
    required this.reason,
    this.avgPing,
  });

  final DateTime start, end;
  final String server;
  final int down, up;
  final EndReason reason;

  /// Средняя задержка по проверкам канала за сессию (мс); null — не мерили.
  final int? avgPing;

  Duration get length => end.difference(start);

  Map<String, dynamic> toJson() => {
        's': start.millisecondsSinceEpoch,
        'e': end.millisecondsSinceEpoch,
        'n': server,
        'd': down,
        'u': up,
        'r': reason.name,
        if (avgPing != null) 'p': avgPing,
      };

  static Session? fromJson(Object? j) {
    if (j is! Map) return null;
    final s = (j['s'] as num?)?.toInt(), e = (j['e'] as num?)?.toInt();
    if (s == null || e == null) return null;
    return Session(
      start: DateTime.fromMillisecondsSinceEpoch(s),
      end: DateTime.fromMillisecondsSinceEpoch(e),
      server: '${j['n'] ?? ''}',
      down: (j['d'] as num?)?.toInt() ?? 0,
      up: (j['u'] as num?)?.toInt() ?? 0,
      reason: EndReason.values.where((r) => r.name == j['r']).firstOrNull ?? EndReason.dropped,
      avgPing: (j['p'] as num?)?.toInt(),
    );
  }
}

/// Журнал сессий: 90 дней, не больше 500 записей (P3-1).
class SessionLog {
  final List<Session> sessions = [];

  static const keepDays = 90;
  static const keepMax = 500;

  DateTime? _start;
  String _server = '';
  int _pingSum = 0, _pingN = 0;

  /// Идёт ли сессия.
  bool get running => _start != null;

  void begin(String server, {DateTime? now}) {
    _start = now ?? DateTime.now();
    _server = server;
    _pingSum = 0;
    _pingN = 0;
  }

  void notePing(int ms) {
    if (_start == null || ms <= 0) return;
    _pingSum += ms;
    _pingN++;
  }

  /// Закрыть текущую сессию; короче 5 секунд не записывается.
  Session? end(EndReason reason, {required int down, required int up, DateTime? now}) {
    final s = _start;
    if (s == null) return null;
    _start = null;
    final e = now ?? DateTime.now();
    if (e.difference(s).inSeconds < 5) return null;
    final rec = Session(
      start: s,
      end: e,
      server: _server,
      down: down,
      up: up,
      reason: reason,
      avgPing: _pingN == 0 ? null : (_pingSum / _pingN).round(),
    );
    sessions.add(rec);
    _trim(e);
    return rec;
  }

  void _trim(DateTime now) {
    final cut = now.subtract(const Duration(days: keepDays));
    sessions.removeWhere((s) => s.end.isBefore(cut));
    if (sessions.length > keepMax) sessions.removeRange(0, sessions.length - keepMax);
  }

  String encode() => jsonEncode(sessions.map((s) => s.toJson()).toList());

  void decode(String? text) {
    sessions.clear();
    if (text == null || text.isEmpty) return;
    try {
      final j = jsonDecode(text);
      if (j is List) sessions.addAll(j.map(Session.fromJson).whereType<Session>());
    } catch (_) {}
  }

  Iterable<Session> since(DateTime t) => sessions.where((s) => !s.end.isBefore(t));

  /// Причины окончания за период: причина → сколько раз.
  Map<EndReason, int> reasons(DateTime from) {
    final out = <EndReason, int>{};
    for (final s in since(from)) {
      out[s.reason] = (out[s.reason] ?? 0) + 1;
    }
    return out;
  }

  /// Серверы за период: название → (трафик, время), от больших к малым.
  List<(String, int, Duration)> servers(DateTime from) {
    final m = <String, (int, Duration)>{};
    for (final s in since(from)) {
      final c = m[s.server] ?? (0, Duration.zero);
      m[s.server] = (c.$1 + s.down + s.up, c.$2 + s.length);
    }
    final list = [for (final e in m.entries) (e.key, e.value.$1, e.value.$2)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  }
}
