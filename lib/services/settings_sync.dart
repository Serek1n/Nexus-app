import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart' as cg;
import 'package:http/http.dart' as http;

import '../l10n.dart';
import 'account_link.dart';

/// Синхронизация настроек между устройствами через бота (P3-3).
///
/// Данные шифруются на устройстве: ключ — PBKDF2-SHA256 (400 000 итераций)
/// из пароля синхронизации, шифр — AES-256-GCM. Бот получает только строку
/// «nexus-sync:1:<соль|nonce|шифротекст|метка>» и номер версии. Подменить
/// данные нельзя: изменённый блок не расшифруется.
class SyncCrypto {
  SyncCrypto(this.password);
  final String password;

  static const prefix = 'nexus-sync:1:';
  static const iterations = 400000;

  List<int>? _salt;
  cg.SecretKey? _key;

  /// Ключ под [salt] (вычисляется один раз — это 1–3 секунды).
  Future<cg.SecretKey> _keyFor(List<int> salt) async {
    if (_key != null && _salt != null && _eq(_salt!, salt)) return _key!;
    final pw = password;
    final bytes = await Isolate.run(() async {
      final k = await cg.Pbkdf2(
              macAlgorithm: cg.Hmac.sha256(), iterations: iterations, bits: 256)
          .deriveKeyFromPassword(password: pw, nonce: salt);
      return k.extractBytes();
    });
    _salt = salt;
    _key = cg.SecretKey(bytes);
    return _key!;
  }

  static bool _eq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static List<int> _random(int n) {
    final r = Random.secure();
    return List.generate(n, (_) => r.nextInt(256));
  }

  Future<String> seal(Map<String, dynamic> data) async {
    final salt = _salt ?? _random(16);
    final key = await _keyFor(salt);
    final box = await cg.AesGcm.with256bits()
        .encrypt(utf8.encode(jsonEncode(data)), secretKey: key, nonce: _random(12));
    return prefix +
        base64Url
            .encode([...salt, ...box.nonce, ...box.cipherText, ...box.mac.bytes])
            .replaceAll('=', '');
  }

  /// null — неверный пароль или чужие данные.
  Future<Map<String, dynamic>?> open(String blob) async {
    if (!blob.startsWith(prefix)) return null;
    var b64 = blob.substring(prefix.length);
    b64 += '=' * ((4 - b64.length % 4) % 4);
    final List<int> raw;
    try {
      raw = base64Url.decode(b64);
    } catch (_) {
      return null;
    }
    if (raw.length < 16 + 12 + 16 + 2) return null;
    final key = await _keyFor(raw.sublist(0, 16));
    try {
      final plain = await cg.AesGcm.with256bits().decrypt(
          cg.SecretBox(raw.sublist(28, raw.length - 16),
              nonce: raw.sublist(16, 28), mac: cg.Mac(raw.sublist(raw.length - 16))),
          secretKey: key);
      final j = jsonDecode(utf8.decode(plain));
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null;
    }
  }
}

class SyncConflict implements Exception {
  SyncConflict(this.ver);
  final int ver;
}

/// Запросы к боту: /api/sync/pull|push|delete по токену устройства.
abstract final class SyncApi {
  static Future<(int, Map<String, dynamic>)> _post(String api, String path, String token,
      [Map<String, Object?>? body]) async {
    final c = http.Client();
    try {
      final r = await c
          .post(Uri.parse('$api$path'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode(body ?? const {}))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 401) throw LinkRevoked();
      if (r.bodyBytes.length > 256 * 1024) throw Exception(tr('Бот прислал странный ответ'));
      Map<String, dynamic> j = const {};
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map<String, dynamic>) j = d;
      } catch (_) {}
      return (r.statusCode, j);
    } finally {
      c.close();
    }
  }

  /// (версия, блок или null).
  static Future<(int, String?)> pull(String api, String token) async {
    final (st, j) = await _post(api, '/api/sync/pull', token);
    if (st == 404) throw Exception(tr('Бот не поддерживает синхронизацию — обновите бота'));
    if (st != 200) throw Exception(tr('Синхронизация недоступна (код {0})', [st]));
    final blob = j['blob'];
    return ((j['ver'] as num?)?.toInt() ?? 0, blob is String ? blob : null);
  }

  /// Новая версия; [SyncConflict] — кто-то записал раньше.
  static Future<int> push(String api, String token, String blob, int base) async {
    final (st, j) = await _post(api, '/api/sync/push', token, {'blob': blob, 'base': base});
    final ver = (j['ver'] as num?)?.toInt() ?? 0;
    if (st == 409) throw SyncConflict(ver);
    if (st == 413) throw Exception(tr('Слишком много данных для синхронизации'));
    if (st != 200) throw Exception(tr('Синхронизация недоступна (код {0})', [st]));
    return ver;
  }

  static Future<void> delete(String api, String token) async {
    await _post(api, '/api/sync/delete', token);
  }
}

/// Объединение: подписки и избранное складываются (ничего не пропадает),
/// остальное — от более свежей стороны целиком.
Map<String, dynamic> mergeSync(Map<String, dynamic> local, Map<String, dynamic> remote) {
  final lt = (local['t'] as num?)?.toInt() ?? 0;
  final rt = (remote['t'] as num?)?.toInt() ?? 0;
  final newer = rt > lt ? remote : local;
  List<T> union<T>(Object? a, Object? b, String Function(T) key) {
    final out = <T>[];
    final seen = <String>{};
    for (final x in [...?(a as List?)?.whereType<T>(), ...?(b as List?)?.whereType<T>()]) {
      if (seen.add(key(x))) out.add(x);
    }
    return out;
  }

  return {
    ...newer,
    't': max(lt, rt),
    'subs': union<Map>(local['subs'], remote['subs'], (m) => '${m['url']}'),
    'favorites': union<String>(local['favorites'], remote['favorites'], (s) => s),
  };
}
