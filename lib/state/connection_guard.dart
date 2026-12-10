import 'dart:async';

/// Порядок операций с ядром и намерение пользователя (NET-11).
///
/// Раньше на Android и iOS «Подключить» и «Отключить» шли к ядру
/// одновременно: быстрое «Подключить → Отключить» заканчивалось включённым
/// VPN при надписи «Отключено». Теперь:
///  * все операции с ядром идут строго по очереди ([serial]);
///  * у каждой попытки подключения есть номер; «Отключить» или новая попытка
///    делают старый номер устаревшим ([isCurrent]) — результат устаревшей
///    попытки не принимается;
///  * сообщение ядра «подключено», пришедшее вскоре после «Отключить»,
///    — запоздавший ответ, а не включение из плитки или виджета
///    ([adoptExternal] → false, ядро надо остановить).
class ConnectionGuard {
  ConnectionGuard({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// Сколько после «Отключить» сообщение «подключено» считается запоздавшим.
  static const lateWindow = Duration(seconds: 45);

  int _gen = 0;
  bool _want = false;
  DateTime? _stoppedAt;
  Future<void> _queue = Future.value();

  /// Пользователь хочет быть подключённым.
  bool get wantConnected => _want;

  /// Номер текущей попытки (для тестов и журнала).
  int get generation => _gen;

  /// Новая попытка подключения; вернувшийся номер передаётся в [isCurrent].
  int beginConnect() {
    _want = true;
    _stoppedAt = null;
    return ++_gen;
  }

  /// Пользователь (или Nexus по ошибке) отключил VPN: все начатые попытки
  /// устарели.
  void userDisconnect() {
    _want = false;
    _stoppedAt = _now();
    _gen++;
  }

  /// VPN подняли не из приложения (плитка, виджет, система). Включаем
  /// «хочу быть подключённым».
  void markExternalConnect() {
    _want = true;
    _stoppedAt = null;
  }

  /// Результат попытки [gen] ещё нужен.
  bool isCurrent(int gen) => gen == _gen && _want;

  /// Ядро сообщило «подключено», а приложение этого не ждало. true — это
  /// включение извне (плитка, виджет); false — запоздавший ответ на
  /// отменённую попытку: ядро нужно остановить.
  bool adoptExternal() {
    final s = _stoppedAt;
    if (s != null && _now().difference(s) < lateWindow) return false;
    markExternalConnect();
    return true;
  }

  /// Операции с ядром — строго по очереди; ошибка одной не останавливает
  /// следующие.
  Future<T> serial<T>(Future<T> Function() op) {
    final next = _queue.then((_) => op());
    _queue = next.then((_) {}, onError: (_) {});
    return next;
  }
}
