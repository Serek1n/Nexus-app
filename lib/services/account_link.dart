import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../l10n.dart';

/// «Войти через Discord / Telegram»: привязка Nexus к аккаунту в боте.
///
/// Nexus получает у бота код, человек подтверждает его в боте, и Nexus
/// получает ссылку подписки и свой токен устройства. По токену Nexus при
/// каждом обновлении спрашивает у бота актуальную ссылку: после перевыпуска
/// ссылки или переезда бота на другой адрес подписка обновится сама.
///
/// Протокол — в начале device_link.py бота (версия 1).
enum LinkKind { discord, telegram }

extension LinkKindName on LinkKind {
  String get id => name;

  String get title => switch (this) {
        LinkKind.discord => 'Discord',
        LinkKind.telegram => 'Telegram',
      };

  static LinkKind? parse(String? v) =>
      LinkKind.values.where((k) => k.name == v).firstOrNull;
}

/// Адреса ботов задаются при сборке (переменные репозитория
/// LINK_DISCORD_URL и LINK_TELEGRAM_URL). Пусто — кнопки входа нет.
const _discordApi = String.fromEnvironment('LINK_DISCORD_URL');
const _telegramApi = String.fromEnvironment('LINK_TELEGRAM_URL');

class LinkStart {
  LinkStart({
    required this.code,
    required this.poll,
    required this.until,
    required this.interval,
    this.openUrl,
    this.how,
  });

  final String code;
  final String poll;
  final DateTime until;
  final Duration interval;

  /// Куда ведёт кнопка «Открыть Telegram/Discord» (только https).
  final String? openUrl;

  /// Подсказка бота: что сделать с кодом.
  final String? how;
}

class LinkResult {
  LinkResult({
    required this.token,
    required this.subUrl,
    required this.api,
    this.account = '',
    this.name,
  });

  final String token;
  final String subUrl;
  final String api;
  final String account;

  /// Название подписки от бота (NEXUS VPN).
  final String? name;
}

class LinkSync {
  LinkSync({required this.active, this.subUrl, this.account, this.api});
  final bool active;
  final String? subUrl;
  final String? account;
  final String? api;
}

/// Бот ответил, что устройство отвязано (401).
class LinkRevoked implements Exception {
  @override
  String toString() => tr('Устройство отключено в боте');
}

/// Код истёк или уже использован.
class LinkExpired implements Exception {
  @override
  String toString() => tr('Код истёк — получите новый');
}

abstract final class AccountLink {
  /// Боты, к которым можно привязаться в этой сборке.
  static Map<LinkKind, String> get bots => {
        if (_safeApi(_discordApi) != null) LinkKind.discord: _safeApi(_discordApi)!,
        if (_safeApi(_telegramApi) != null) LinkKind.telegram: _safeApi(_telegramApi)!,
      };

  /// Адрес бота: только https, без пути, запроса и данных входа.
  static String? _safeApi(String? v) {
    if (v == null || v.isEmpty || v.length > 200) return null;
    final u = Uri.tryParse(v.trim());
    if (u == null || u.scheme != 'https' || u.host.isEmpty || u.userInfo.isNotEmpty) {
      return null;
    }
    // Путь оставляем (бот может стоять за nginx по префиксу), запрос — нет.
    final path = u.path.replaceAll(RegExp(r'/+$'), '');
    return Uri(
            scheme: 'https',
            host: u.host,
            port: u.hasPort ? u.port : null,
            path: path.isEmpty ? null : path)
        .toString();
  }

  /// Ссылка подписки из ответа бота: только http(s), разумной длины.
  static String? _safeSub(Object? v) {
    if (v is! String || v.length > 2048) return null;
    final u = Uri.tryParse(v);
    if (u == null || !(u.scheme == 'https' || u.scheme == 'http') || u.host.isEmpty) return null;
    return v;
  }

  static String _device() {
    final os = switch (Platform.operatingSystem) {
      'android' => 'Android',
      'ios' => 'iPhone',
      'macos' => 'Mac',
      'linux' => 'Linux',
      _ => 'Windows',
    };
    // Имя компьютера помогает различать устройства в списке бота.
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      final h = Platform.localHostname.trim();
      if (h.isNotEmpty && h.length <= 30) return 'Nexus · $os ($h)';
    }
    return 'Nexus · $os';
  }

  static Future<(int, Map<String, dynamic>)> _post(String api, String path,
      {Map<String, Object?>? body, String? token}) async {
    final c = http.Client();
    try {
      final r = await c
          .post(Uri.parse('$api$path'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: jsonEncode(body ?? const {}))
          .timeout(const Duration(seconds: 15));
      if (r.bodyBytes.length > 64 * 1024) throw Exception(tr('Бот прислал странный ответ'));
      Map<String, dynamic> j = const {};
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map<String, dynamic>) j = d;
      } catch (_) {}
      if (r.statusCode == 429) {
        throw Exception(tr('Слишком много попыток — подождите пару минут'));
      }
      if (r.statusCode >= 500) {
        throw Exception(tr('Бот сейчас недоступен — попробуйте позже'));
      }
      return (r.statusCode, j);
    } on TimeoutException {
      throw Exception(tr('Бот не ответил — проверьте интернет'));
    } on SocketException {
      throw Exception(tr('Не удалось связаться с ботом — проверьте интернет'));
    } on HandshakeException {
      throw Exception(tr('Не удалось связаться с ботом — проверьте интернет'));
    } finally {
      c.close();
    }
  }

  /// Новый код для подтверждения в боте.
  static Future<LinkStart> start(String api) async {
    final (st, j) = await _post(api, '/api/link/start', body: {'device': _device()});
    final code = j['code'], poll = j['poll'];
    if (st != 200 || code is! String || poll is! String ||
        !RegExp(r'^\d{4,8}$').hasMatch(code)) {
      throw Exception(tr('Бот не выдал код — попробуйте позже'));
    }
    final ttl = (j['expires_in'] as num?)?.toInt() ?? 600;
    final iv = ((j['interval'] as num?)?.toInt() ?? 3).clamp(2, 15);
    final open = j['open_url'];
    final how = j['how'];
    return LinkStart(
      code: code,
      poll: poll,
      until: DateTime.now().add(Duration(seconds: ttl.clamp(60, 3600))),
      interval: Duration(seconds: iv),
      openUrl: open is String && _safeApi(open) != null ? open : null,
      how: how is String && how.length <= 300 ? how : null,
    );
  }

  /// Подтвердил ли человек код. null — ещё ждём.
  static Future<LinkResult?> poll(String api, LinkStart s) async {
    final (st, j) = await _post(api, '/api/link/poll', body: {'poll': s.poll});
    if (st == 404) throw LinkExpired();
    if (st != 200 || j['status'] == 'pending') return null;
    final token = j['token'], sub = _safeSub(j['sub_url']);
    if (j['status'] != 'ok' || token is! String || token.isEmpty || token.length > 128 ||
        sub == null) {
      throw Exception(tr('Бот прислал странный ответ'));
    }
    final acc = j['account'], name = j['name'];
    return LinkResult(
      token: token,
      subUrl: sub,
      // Бот может работать на другом адресе, чем в сборке (переезд домена).
      api: _safeApi(j['api'] as String?) ?? api,
      account: acc is String && acc.length <= 60 ? acc : '',
      name: name is String && name.isNotEmpty && name.length <= 60 ? name : null,
    );
  }

  /// Актуальная ссылка подписки по токену устройства.
  static Future<LinkSync> sync(String api, String token) async {
    final (st, j) = await _post(api, '/api/link/sync', token: token);
    if (st == 401) throw LinkRevoked();
    if (st != 200) throw Exception(tr('Бот прислал странный ответ'));
    final acc = j['account'];
    return LinkSync(
      active: j['active'] == true,
      subUrl: _safeSub(j['sub_url']),
      account: acc is String && acc.length <= 60 ? acc : null,
      api: _safeApi(j['api'] as String?),
    );
  }

  /// Отвязать устройство (без ответа — не страшно: токен просто забудем).
  static Future<void> unlink(String api, String token) async {
    try {
      await _post(api, '/api/link/unlink', token: token);
    } catch (_) {}
  }
}
