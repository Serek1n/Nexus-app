import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../l10n.dart';
import '../services/naive_profile.dart';

/// Официальный клиент NaiveProxy работает отдельным процессом. Xray
/// направляет выбранные правилами соединения в его локальный SOCKS5.
class NaiveBridge {
  static String get executableName =>
      Platform.isWindows ? 'nexus-naive.exe' : 'nexus-naive';

  /// При аварийном завершении Nexus дочерний процесс может остаться.
  static Future<void> stopOrphans() async {
    try {
      if (Platform.isWindows) {
        final user = Platform.environment['USERNAME'];
        if (user == null || user.isEmpty) return;
        final domain = Platform.environment['USERDOMAIN'];
        final account = domain == null ? user : '$domain\\$user';
        await Process.run('taskkill', [
          '/FI',
          'USERNAME eq $account',
          '/IM',
          executableName,
          '/F',
        ]);
      } else {
        final user = Platform.environment['USER'];
        if (user == null || user.isEmpty) return;
        await Process.run('pkill', ['-u', user, '-x', executableName]);
      }
    } catch (_) {
      // Утилита может отсутствовать в минимальной системе.
    }
  }

  static List<Map<String, dynamic>> outbounds(Map<String, dynamic> config) =>
      (config['outbounds'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((outbound) => outbound['protocol'] == naiveOutboundProtocol)
          .toList();

  static Future<Process> attach(
    List<Map<String, dynamic>> outbounds, {
    required String executable,
    required Directory dataDirectory,
    required Future<int> Function() freePort,
    required Future<bool> Function(int) portOpen,
  }) async {
    if (!await File(executable).exists()) {
      throw Exception(tr(
          'Компонент NaiveProxy отсутствует. Установите полный пакет Nexus'));
    }

    final random = Random.secure();
    String token() =>
        List.generate(24, (_) => random.nextInt(36).toRadixString(36)).join();
    final listens = <String>[];
    final endpoints = <String>[];
    final ports = <int>{};

    for (final outbound in outbounds) {
      final settings = outbound['settings'] as Map;
      final link = settings['link'] as String;
      final profile = parseNaiveLink(link);
      if (profile == null) {
        throw FormatException(tr('Некорректная ссылка NaiveProxy'));
      }
      final port = await freePort();
      if (!ports.add(port)) {
        throw Exception(tr('Не удалось выделить порт для NaiveProxy'));
      }
      final user = token(), pass = token();
      listens.add('socks://$user:$pass@127.0.0.1:$port');
      endpoints.add(profile.endpoint.toString());
      outbound['protocol'] = 'socks';
      outbound['settings'] = {
        'address': '127.0.0.1',
        'port': port,
        'user': user,
        'pass': pass,
      };
      outbound.remove('streamSettings');
    }

    final json = jsonEncode({'listen': listens, 'proxy': endpoints});
    Directory? configDir;
    Process? process;
    var ready = false;
    try {
      var argument = '/dev/stdin';
      if (Platform.isWindows) {
        await dataDirectory.create(recursive: true);
        configDir = await dataDirectory.createTemp('naive-');
        argument = '${configDir.path}\\config.json';
        await File(argument).writeAsString(json, flush: true);
      }
      process = await Process.start(executable, [argument]);
      // Вывод стороннего процесса может содержать URL с авторизацией.
      unawaited(process.stdout.drain<void>());
      unawaited(process.stderr.drain<void>());
      if (!Platform.isWindows) process.stdin.write(json);
      await process.stdin.close();
      var exited = false;
      unawaited(process.exitCode.then((_) => exited = true));
      for (var attempt = 0; attempt < 30 && !exited; attempt++) {
        final results = await Future.wait(ports.map(portOpen));
        if (results.every((open) => open) && !exited) {
          ready = true;
          return process;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } catch (_) {
      // Не включаем путь, конфиг или URL стороннего процесса в журнал.
    } finally {
      if (!ready) process?.kill();
      if (configDir != null) {
        try {
          await configDir.delete(recursive: true);
        } on FileSystemException {
          final file = File('${configDir.path}\\config.json');
          if (await file.exists()) await file.writeAsString('', flush: true);
        }
      }
    }
    throw Exception(tr('Не удалось запустить NaiveProxy'));
  }
}
