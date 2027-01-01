import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../changelog.dart' show appVersion, appVersionLabel;
import '../core/vpn_core.dart';
import '../ui/theme.dart' show NX, Season;
import '../services/account_link.dart';
import 'connection_guard.dart';
import '../services/server_score.dart';
import '../services/route_inspector.dart';
import '../services/session_log.dart';
import '../services/conn_profiles.dart';
import '../services/route_rules.dart';
import '../services/settings_sync.dart';
import '../services/pin.dart';
import '../services/deep_links.dart';
import '../services/app_updater.dart';
import '../services/backup.dart';
import '../services/support_report.dart';
import '../models.dart';
import '../platform/hotkey.dart';
import '../platform/android_system.dart';
import '../platform/links.dart';
import '../platform/keyring_box.dart';
import '../platform/win_dpapi.dart';
import '../services/config_builder.dart';
import '../services/net_probe.dart';
import '../services/naive_profile.dart';
import '../services/ru_apps.dart';
import '../services/subscription_service.dart';
import '../services/traffic_log.dart';
import '../l10n.dart';

/// Состояние приложения: подписки, серверы, подключение, настройки.
/// Название системы для отчёта и раздела «О приложении».
String platformName() => Platform.isWindows
    ? 'Windows'
    : Platform.isMacOS
        ? 'macOS'
        : Platform.isLinux
            ? 'Linux'
            : Platform.isIOS
                ? 'iOS'
                : 'Android';

class AppState extends ChangeNotifier {
  AppState() : core = VpnCore.create();

  /// Для снимков экрана и тестов: своё ядро вместо настоящего.
  @visibleForTesting
  AppState.withCore(this.core);

  /// Для снимков экрана: показать интерфейс ПК на любой системе.
  @visibleForTesting
  static bool? debugDesktop;

  final VpnCore core;
  late SharedPreferences _prefs;

  final List<Subscription> subscriptions = [];
  final List<ServerProfile> servers = [];
  AppSettings settings = AppSettings();

  String? selectedId;
  ConnState state = ConnState.disconnected;
  /// Статистика обновляется каждую секунду — держим её отдельно,
  /// чтобы не перерисовывать весь интерфейс.
  final statsNotifier = ValueNotifier<ConnStats>(const ConnStats());
  ConnStats get stats => statsNotifier.value;
  bool windowVisible = true;
  DateTime? connectedAt;
  String? lastError;
  Future<void>? _allPings;
  bool get pingingAll => _allPings != null;
  final Set<String> refreshing = {};
  String coreVersion = '…';
  bool coreUpdating = false;
  String? coreUpdateStatus;

  // ─── обновление приложения ───
  AppUpdate? appUpdate;
  File? updateFile;
  double? updateProgress;
  bool checkingUpdate = false;
  String? updateStatus;

  /// Закрытие приложения (Windows задаёт его, чтобы установщик мог заменить файлы).
  Future<void> Function()? quitApp;

  StreamSubscription? _stSub, _statsSub;

  /// Трафик через VPN по дням.
  final traffic = TrafficLog();

  /// История серверов (задержка, потери, исходы подключений) — для оценки
  /// и выбора лучшего (server_score.dart).
  final serverBook = ServerStatsBook();

  /// Журнал сессий: сервер, трафик, причина окончания (session_log.dart).
  final sessions = SessionLog();

  /// Почему сейчас закончится сессия (ставится перед отключением).
  EndReason? _endReason;

  String get _sessionName =>
      settings.autoMode ? tr('Авто') : (selected?.cleanName ?? '—');

  void clearSessions() {
    sessions.sessions.clear();
    _prefs.setString('sessionLog', sessions.encode());
  }

  void _endSession(EndReason reason) {
    final st = statsNotifier.value;
    if (sessions.end(reason, down: st.download, up: st.upload) != null) {
      _prefs.setString('sessionLog', sessions.encode());
    }
  }
  Timer? _bookSave;

  void _saveBookSoon() {
    if (_bookSave?.isActive ?? false) return;
    _bookSave = Timer(const Duration(seconds: 20),
        () => _prefs.setString('serverStats', serverBook.encode()));
  }

  void _noteLatency(ServerProfile s, int? ms) {
    if (ms == null) return;
    serverBook.of(s.aliasKey).addLatency(ms);
    _saveBookSoon();
  }

  /// Инспектор маршрутов: куда пойдёт [input] (домен или IP) с текущими
  /// настройками и выбранным сервером.
  Future<RouteVerdict> inspectRoute(String input) async {
    final s = selected;
    if (s == null) throw Exception(tr('Сначала добавьте подписку или сервер'));
    final cfg = jsonDecode(settings.autoMode ? _autoConfig(s) : _configFor(s))
        as Map<String, dynamic>;
    final tunnel = isIos ||
        (!isDesktop && settings.androidVpnMode) ||
        (isDesktop && settings.windowsTun);
    return RouteInspector(geoDir: core.geoDir, tunnel: tunnel).inspect(
      cfg,
      input,
      resolve: (d) async => [
        for (final a in await InternetAddress.lookup(d).timeout(const Duration(seconds: 5)))
          a.address
      ],
    );
  }

  // ───────────── синхронизация между устройствами (settings_sync.dart) ─────────────

  SyncCrypto? _sync;
  Timer? _syncTimer, _syncPull;
  bool syncBusy = false;

  /// Последняя синхронизация или её ошибка — для строки в настройках.
  String? syncStatus;

  /// Подписка, через бота которой идёт синхронизация (первая привязанная).
  Subscription? get syncAccount => subscriptions.where((x) => x.linked).firstOrNull;

  bool get syncOn => _sync != null && syncAccount != null;

  Future<void> _loadSync() async {
    try {
      final raw = await _readSecret('syncPass');
      final j = jsonDecode(raw);
      if (j is Map && j['p'] is String) _sync = SyncCrypto(j['p'] as String);
    } catch (_) {}
  }

  /// Включить синхронизацию с паролем [password] (одинаковым на всех
  /// устройствах) и сразу синхронизировать.
  Future<void> enableSync(String password) async {
    if (password.length < 8) throw Exception(tr('Пароль — не короче 8 символов'));
    if (syncAccount == null) {
      throw Exception(tr('Сначала войдите через Discord или Telegram — синхронизация идёт через бота'));
    }
    final c = SyncCrypto(password);
    // Пароль проверяем на данных, которые уже лежат у бота.
    final acc = syncAccount!;
    final (_, blob) = await SyncApi.pull(acc.linkApi!, acc.linkToken!);
    if (blob != null && await c.open(blob) == null) {
      throw Exception(tr('Пароль не подходит к данным, уже сохранённым другим устройством'));
    }
    _sync = c;
    _syncSig = _syncSignature();
    await _writeSecret('syncPass', jsonEncode({'p': password}));
    await syncNow();
  }

  Future<void> disableSync({bool wipe = false}) async {
    final acc = syncAccount;
    _sync = null;
    _syncTimer?.cancel();
    await _prefs.remove('syncPass');
    _prefs.remove('syncVer');
    syncStatus = null;
    notifyListeners();
    if (wipe && acc != null && acc.linked) {
      await SyncApi.delete(acc.linkApi!, acc.linkToken!);
    }
  }

  /// Что синхронизируется: подписки (ссылки), избранное, свои правила,
  /// профили, названия серверов и вид интерфейса. Ключи серверов,
  /// PIN и токены устройств — нет.
  Map<String, dynamic> _syncPayload() => {
        'v': 1,
        't': _prefs.getInt('syncChangedAt') ?? 0,
        'subs': [
          for (final x in subscriptions) {'url': x.url, 'title': x.title}
        ],
        'favorites': settings.favorites,
        'rules': settings.rules.map((r) => r.toJson()).toList(),
        'profiles': settings.profiles.map((p) => p.toJson()).toList(),
        'aliases': settings.aliases,
        'pick': settings.pickProfile,
        'ui': {'theme': settings.theme, 'pro': settings.proMode},
      };

  Future<void> _applySync(Map<String, dynamic> d) async {
    _syncApplying = true;
    try {
      await _applySyncInner(d);
    } finally {
      _syncApplying = false;
      _syncSig = _syncSignature();
    }
  }

  Future<void> _applySyncInner(Map<String, dynamic> d) async {
    final rules = ((d['rules'] as List?) ?? const [])
        .map(RouteRule.fromJson)
        .whereType<RouteRule>()
        .toList();
    final profiles = ((d['profiles'] as List?) ?? const [])
        .map(ConnProfile.fromJson)
        .whereType<ConnProfile>()
        .toList();
    final ui = (d['ui'] as Map?) ?? const {};
    settings
      ..favorites = ((d['favorites'] as List?) ?? const []).whereType<String>().toList()
      ..profiles = profiles
      ..aliases = ((d['aliases'] as Map?) ?? const {})
          .map((k, v) => MapEntry('$k', '$v'))
      ..pickProfile = d['pick'] as String? ?? settings.pickProfile
      ..theme = ui['theme'] as String? ?? settings.theme
      ..proMode = ui['pro'] as bool? ?? settings.proMode;
    settings.setRules(rules);
    _applyAliases();
    _save();
    // Новые подписки с других устройств — добавляем (свои не удаляем).
    final have = subscriptions.map((x) => subKey(x.url)).toSet();
    for (final m in ((d['subs'] as List?) ?? const []).whereType<Map>()) {
      final url = m['url'];
      if (url is String && isHttpUrl(url) && !have.contains(subKey(url))) {
        try {
          final sub = await addSubscription(url);
          if (m['title'] is String) sub.title = m['title'] as String;
        } catch (_) {}
      }
    }
    applyTheme();
    notifyListeners();
  }

  /// Забрать изменения других устройств, объединить и отправить свои.
  Future<void> syncNow() async {
    final c = _sync, acc = syncAccount;
    if (c == null || acc == null || !acc.linked || syncBusy) return;
    syncBusy = true;
    notifyListeners();
    try {
      for (var attempt = 0; attempt < 3; attempt++) {
        final (ver, blob) = await SyncApi.pull(acc.linkApi!, acc.linkToken!);
        var data = _syncPayload();
        if (blob != null) {
          final remote = await c.open(blob);
          if (remote == null) {
            throw Exception(tr('Пароль синхронизации не подходит к данным у бота — введите его заново'));
          }
          final merged = mergeSync(data, remote);
          if (jsonEncode(merged) != jsonEncode(data)) {
            await _applySync(merged);
            data = _syncPayload()..['t'] = merged['t'];
          }
        }
        if (blob != null && ver == (_prefs.getInt('syncVer') ?? -1) &&
            (_prefs.getInt('syncChangedAt') ?? 0) <= (_prefs.getInt('syncPushedAt') ?? 0)) {
          break; // у бота уже наша версия
        }
        try {
          final nv = await SyncApi.push(acc.linkApi!, acc.linkToken!, await c.seal(data), ver);
          await _prefs.setInt('syncVer', nv);
          _syncSig = _syncSignature();
          await _prefs.setInt('syncPushedAt', (data['t'] as num?)?.toInt() ?? 0);
          break;
        } on SyncConflict {
          continue; // кто-то успел раньше — забираем и объединяем заново
        }
      }
      syncStatus = tr('Синхронизировано {0}', [_hhmm(DateTime.now())]);
    } on LinkRevoked {
      syncStatus = tr('Устройство отключено в боте — синхронизация остановлена');
    } catch (e) {
      syncStatus = _msg(e);
    } finally {
      syncBusy = false;
      notifyListeners();
    }
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String? _syncSig;
  bool _syncApplying = false;

  String _syncSignature() => jsonEncode(_syncPayload()..remove('t'));

  /// Вызывается при каждом сохранении: если синхронизируемое изменилось —
  /// отметить время и отправить через 20 с.
  void _syncCheck() {
    if (_sync == null || _syncApplying) return;
    final sig = _syncSignature();
    if (_syncSig == null) {
      _syncSig = sig;
      return;
    }
    if (sig == _syncSig) return;
    _syncSig = sig;
    _prefs.setInt('syncChangedAt', DateTime.now().millisecondsSinceEpoch);
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 20), syncNow);
  }

  // ───────────── профили подключения (conn_profiles.dart) ─────────────

  ConnProfile? get activeProfile => settings.profiles
      .where((p) => p.id == settings.activeProfile)
      .firstOrNull;

  /// Настройки поменяли после выбора профиля.
  bool get profileModified => activeProfile?.differsFrom(settings) ?? false;

  Future<void> applyProfile(ConnProfile p) async {
    updateSettings((s) {
      p.applyTo(s);
      s.activeProfile = p.id;
    });
    await reconnectIfActive();
  }

  /// Сохранить текущие настройки как профиль (новый или поверх [id]).
  ConnProfile saveProfile(String name, {String? id}) {
    final pid = id ?? 'p${DateTime.now().millisecondsSinceEpoch}';
    final p = ConnProfile.capture(settings, id: pid, name: name.trim().isEmpty ? tr('Профиль') : name.trim());
    updateSettings((s) {
      final i = s.profiles.indexWhere((x) => x.id == pid);
      if (i >= 0) {
        s.profiles[i] = p;
      } else {
        s.profiles.add(p);
      }
      s.activeProfile = pid;
    });
    return p;
  }

  void addProfileTemplate(ConnProfile t) {
    updateSettings((s) {
      final id = '${t.id}-${DateTime.now().millisecondsSinceEpoch}';
      s.profiles.add(ConnProfile.fromJson({...t.toJson(), 'id': id})!);
    });
  }

  void renameProfile(ConnProfile p, String name) =>
      updateSettings((_) => p.name = name.trim().isEmpty ? p.name : name.trim());

  void deleteProfile(ConnProfile p) => updateSettings((s) {
        s.profiles.removeWhere((x) => x.id == p.id);
        if (s.activeProfile == p.id) s.activeProfile = null;
      });

  /// Последний выбор «лучшего сервера»: сервер и почему он.
  (ServerProfile, ServerScore)? lastPick;

  PickProfile get pickProfile => PickProfileInfo.parse(settings.pickProfile);

  ServerScore scoreOf(ServerProfile s) =>
      scoreServer(s, serverBook.byKey[s.aliasKey], pickProfile);
  Timer? _subTimer, _updTimer, _startPing;

  bool get isDesktop =>
      debugDesktop ??
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Сохранённые данные загружены (до этого интерфейс не знает, есть ли
  /// у пользователя подписки).
  bool ready = false;

  ServerProfile? get selected {
    for (final s in servers) {
      if (s.id == selectedId) return s;
    }
    return servers.isEmpty ? null : servers.first;
  }

  List<ServerProfile> serversOf(String? subId) =>
      servers.where((s) => s.subscriptionId == subId).toList();

  Subscription? subscriptionOf(ServerProfile s) {
    for (final sub in subscriptions) {
      if (sub.id == s.subscriptionId) return sub;
    }
    return null;
  }

  // ───────────────────────── загрузка / сохранение ─────────────────────────

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    // Случайный идентификатор установки для подписок с лимитом устройств.
    var did = _prefs.getString('deviceId');
    if (did == null || did.length < 16) {
      final r = math.Random.secure();
      did = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
          .join();
      await _prefs.setString('deviceId', did);
    }
    SubscriptionService.deviceId = did;
    SubscriptionService.appVersion = appVersion;
    settings = AppSettings.fromJsonString(_prefs.getString('settings'));
    locked = settings.pinHash != null;
    pinGuard.load();
    L10n.apply(settings.language, PlatformDispatcher.instance.locale.languageCode);
    language.value = L10n.lang;
    applyTheme();
    PlatformDispatcher.instance.onPlatformBrightnessChanged = () {
      if (settings.theme == 'system') applyTheme();
    };
    if (!isDesktop) {
      isTv = await AndroidSystem.isTv();
      unawaited(AndroidSystem.setTileLabels());
      unawaited(AndroidSystem.setBootConnect(settings.bootConnect));
      unawaited(AndroidSystem.setShortcuts());
      unawaited(AndroidSystem.cancelStopTimer());
      unawaited(AndroidSystem.hideInRecents(pinEnabled));
    }
    traffic.load(_prefs);
    serverBook.decode(_prefs.getString('serverStats'));
    sessions.decode(_prefs.getString('sessionLog'));
    await _loadSync();
    try {
      final rawSubs = jsonDecode(await _readSecret('subscriptions'));
      final subs = rawSubs is Map ? (rawSubs['items'] as List? ?? []) : rawSubs as List;
      // PIN из зашифрованного блока главнее настроек: убрать или подменить
      // его в файле настроек не получится.
      if (rawSubs is Map && rawSubs['pin'] is String) {
        if (settings.pinHash != rawSubs['pin']) {
          settings.pinHash = rawSubs['pin'] as String;
          _prefs.setString('settings', settings.toJsonString());
        }
        locked = true;
      }
      subscriptions
        ..clear()
        ..addAll(subs.map((e) => Subscription.fromJson(e)));
      final srv = jsonDecode(await _readSecret('servers')) as List;
      servers
        ..clear()
        ..addAll(srv.map((e) => ServerProfile.fromJson(e)));
      _applyAliases();
      // Старые незашифрованные данные сразу перешифровываем.
      final raw = _prefs.getString('servers');
      if (raw != null && !_isProtected(raw)) _save();
    } catch (_) {}
    if (!isDesktop) {
      await RuAppsUpdater.load();
      unawaited(RuAppsUpdater.refresh());
    }
    if (!isDesktop && settings.secureScreen) {
      unawaited(AndroidSystem.setSecureScreen(true));
    }
    selectedId = _prefs.getString('selected');
    // Уже пользуется Nexus (обновился) — экран первого запуска не нужен.
    if (servers.isNotEmpty && !settings.onboarded) settings.onboarded = true;
    ready = true;
    _syncExpiry();

    _stSub = core.states.listen(_onCoreState);
    _statsSub = core.stats.listen((s) {
      statsNotifier.value = s;
      traffic.onStats(s);
    });
    try {
      await core.init();
    } catch (e) {
      lastError = tr('Ошибка инициализации ядра: {0}', [e]);
    }
    unawaited(refreshBattery());
    core.coreVersion().then((v) {
      coreVersion = v;
      notifyListeners();
    });
    notifyListeners();

    // Сначала подключаемся, подписки обновляем параллельно — запуск быстрее.
    if (settings.autoConnectOnStart && selected != null) {
      unawaited(connect());
    }
    if (settings.autoUpdateOnStart && subscriptions.isNotEmpty) {
      unawaited(refreshAll(silent: true));
    }

    // Синхронизация настроек: забрать изменения других устройств.
    if (_sync != null) {
      _syncSig = _syncSignature();
      _syncPull = Timer(const Duration(seconds: 6), syncNow);
    }

    // Пока приложение открыто — обновляем подписки раз в 6 часов.
    _subTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      // Как просит панель (profile-update-interval), но не реже раза в 6 часов.
      for (final sub in [...subscriptions]) {
        final h = math.min(sub.updateHours ?? 6, 6);
        final stale = DateTime.now().subtract(Duration(hours: h));
        if (sub.updatedAt == null || sub.updatedAt!.isBefore(stale)) {
          unawaited(refresh(sub, silent: true));
        }
      }
    });

    // Обновления приложения: при запуске (не чаще раза в 3 часа) и каждые 6 часов.
    if (AppUpdater.configured && settings.autoUpdateApp) {
      final since = DateTime.now().millisecondsSinceEpoch - settings.lastAppCheck;
      if (since > const Duration(hours: 3).inMilliseconds) {
        unawaited(checkAppUpdate(silent: true));
      }
      _updTimer = Timer.periodic(const Duration(hours: 6),
          (_) => checkAppUpdate(silent: true));
    }

    // Задержки после перезапуска неизвестны («— мс»): один раз меряем их
    // сами, когда запуск и подключение уже прошли.
    _startPing = Timer(const Duration(seconds: 8), () => _autoPing(0));

    // Раз в сутки тихо проверяем обновление ядра Xray.
    final day = const Duration(hours: 20).inMilliseconds;
    if (core.canUpdateCore &&
        settings.autoUpdateCore &&
        DateTime.now().millisecondsSinceEpoch - settings.lastCoreCheck > day) {
      unawaited(updateCore(silent: true));
    }
  }

  /// Проверка новой версии ядра Xray: на Windows — замена ядра,
  /// на Android — поиск обновления приложения со свежим ядром.
  Future<void> updateCore({bool silent = false}) async {
    if (coreUpdating) return;
    coreUpdating = true;
    if (!silent) coreUpdateStatus = tr('Проверяю…');
    notifyListeners();
    try {
      final msg = await core.updateCore();
      coreUpdateStatus = msg;
      settings.lastCoreCheck = DateTime.now().millisecondsSinceEpoch;
      _save();
      coreVersion = await core.coreVersion();
    } catch (e) {
      if (!silent) coreUpdateStatus = _msg(e);
    } finally {
      coreUpdating = false;
      notifyListeners();
    }
  }

  /// Проверяет обновление; если есть — сразу скачивает его в фоне.
  Future<void> checkAppUpdate({bool silent = false}) async {
    if (!AppUpdater.configured || checkingUpdate || updateProgress != null) {
      return;
    }
    checkingUpdate = true;
    if (!silent) updateStatus = tr('Проверяю…');
    notifyListeners();
    try {
      final u = await AppUpdater.check(beta: settings.betaUpdates);
      settings.lastAppCheck = DateTime.now().millisecondsSinceEpoch;
      _save();
      if (u == null) {
        appUpdate = null;
        updateFile = null;
        updateStatus = tr('Установлена последняя версия');
        return;
      }
      // После отката плохую версию сами не предлагаем — только по кнопке.
      if (silent && u.build <= settings.skippedBuild) {
        appUpdate = null;
        updateFile = null;
        updateStatus = tr('{0} пропущена после отката', [u.version]);
        return;
      }
      if (appUpdate?.build != u.build) updateFile = null;
      appUpdate = u;
      updateStatus = null;
      checkingUpdate = false;
      // Только сообщаем: скачивание начнётся, когда нажмут «Установить».
    } catch (e) {
      if (!silent) updateStatus = _msg(e);
    } finally {
      checkingUpdate = false;
      notifyListeners();
    }
  }

  Future<void> _downloadUpdate() async {
    final u = appUpdate;
    if (u == null || updateFile != null || updateProgress != null) return;
    updateProgress = 0;
    notifyListeners();
    var lastPct = -1;
    try {
      updateFile = await AppUpdater.download(u, onProgress: (p) {
        final pct = (p * 100).floor();
        if (pct != lastPct) {
          lastPct = pct;
          updateProgress = p;
          notifyListeners();
        }
      });
    } catch (e) {
      updateStatus = _msg(e);
    } finally {
      updateProgress = null;
      notifyListeners();
    }
  }

  /// Откат (Windows): ставит выбранную старую версию поверх текущей.
  /// Текущая сборка и всё до неё больше не предлагаются автоматически.
  Future<void> rollbackTo(AppRelease r) async {
    final current = await AppUpdater.currentBuild();
    updateStatus = tr('Готовлю {0}…', [r.version]);
    notifyListeners();
    try {
      final u = await AppUpdater.prepare(r);
      settings.skippedBuild = current;
      _save();
      appUpdate = u;
      updateFile = null;
      await installAppUpdate();
    } catch (e) {
      updateStatus = _msg(e);
      notifyListeners();
      rethrow;
    }
  }

  /// Ссылки всех подписок — чтобы перенести их после переустановки.
  String exportSubscriptions() =>
      subscriptions.map((s) => s.url).join('\n');

  /// Ставит обновление (при необходимости сначала скачивает).
  Future<void> installAppUpdate() async {
    if (appUpdate == null) return;
    if (updateFile == null) await _downloadUpdate();
    final f = updateFile;
    if (f == null) return;
    try {
      if (isDesktop) {
        updateStatus = tr('Устанавливаю, Nexus перезапустится…');
        notifyListeners();
        if (state != ConnState.disconnected) await core.disconnect();
        await AppUpdater.install(f);
        await Future.delayed(const Duration(milliseconds: 500));
        await quitApp?.call();
      } else {
        await AppUpdater.install(f);
        updateStatus = tr('Подтвердите установку в системном окне');
      }
    } catch (e) {
      updateStatus = _msg(e);
      // Файл не прошёл повторную проверку и удалён — скачаем заново.
      if (!f.existsSync()) updateFile = null;
    }
    notifyListeners();
  }

  /// Ссылки подписок и ключи серверов хранятся зашифрованными:
  /// на Windows — DPAPI, на Android — ключом из Android Keystore,
  /// на macOS, iOS и Linux — ключом из системной связки ключей.
  static const _aks = 'aks:';

  bool _isProtected(String raw) =>
      raw.startsWith(_aks) ||
      WinDpapi.isProtected(raw) ||
      KeyringBox.isProtected(raw);

  /// Зашифрованные данные не удалось открыть (связка ключей заблокирована
  /// или недоступна). Тогда ничего не перезаписываем — иначе следующее
  /// сохранение затёрло бы подписки пустым списком.
  bool _secretsLocked = false;

  Future<String> _readSecret(String key) async {
    final raw = _prefs.getString(key);
    if (raw == null) return '[]';
    if (raw.startsWith(_aks)) {
      final v = await AndroidSystem.unprotect(raw.substring(_aks.length));
      if (v == null) return _lockSecrets();
      return v;
    }
    if (KeyringBox.isProtected(raw)) {
      final v = await KeyringBox.unprotect(raw);
      if (v == null) {
        _secretsLocked = true;
        lastError = tr('Не удалось открыть системную связку ключей — подписки не загружены. Разблокируйте её (или войдите в систему заново) и перезапустите Nexus');
        return '[]';
      }
      return v;
    }
    return WinDpapi.unprotect(raw) ?? _lockSecrets();
  }

  /// Расшифровать не удалось: зашифрованные данные не трогаем (следующее
  /// сохранение иначе затёрло бы их пустым списком).
  String _lockSecrets() {
    _secretsLocked = true;
    lastError = tr('Не удалось расшифровать сохранённые подписки — они не загружены. Перезапустите устройство; если не поможет — «Сбросить всё» в настройках и добавьте подписку заново');
    return '[]';
  }

  Future<void> _writeSecret(String key, String value) async {
    if (_secretsLocked) return;
    if (Platform.isAndroid) {
      final enc = await AndroidSystem.protect(value);
      // Если Keystore недоступен — не теряем данные, сохраняем как есть.
      await _prefs.setString(key, enc != null ? '$_aks$enc' : value);
    } else if (Platform.isWindows) {
      await _prefs.setString(key, WinDpapi.protect(value));
    } else {
      // macOS, iOS, Linux: AES-GCM, ключ в системной связке ключей.
      await _prefs.setString(key, await KeyringBox.protect(value));
    }
  }

  /// Сохранения выполняются строго по очереди, чтобы старое не затёрло новое.
  Future<void> _saveChain = Future.value();

  /// Дождаться записи всех изменений на диск (перед перезапуском).
  Future<void> flushSaves() {
    traffic.save();
    return _saveChain;
  }

  void _save() {
    _syncCheck();
    // С PIN-кодом подписки сохраняются вместе с его отпечатком в одном
    // зашифрованном блоке: стереть PIN из файла настроек, не потеряв
    // подписки, нельзя.
    final list = subscriptions.map((e) => e.toJson()).toList();
    final subs = jsonEncode(settings.pinHash == null
        ? list
        : {'pin': settings.pinHash, 'items': list});
    final srv = jsonEncode(servers.map((e) => e.toJson()).toList());
    _saveChain = _saveChain.then((_) async {
      await _writeSecret('subscriptions', subs);
      await _writeSecret('servers', srv);
    }).catchError((_) {});
    if (selectedId != null) _prefs.setString('selected', selectedId!);
    _prefs.setString('settings', settings.toJsonString());
    _syncExpiry();
  }

  String _expirySig = '';

  /// Android: системные напоминания за 3 дня и за день до конца подписок
  /// (приходят, даже если Nexus закрыт).
  void _syncExpiry() {
    if (isDesktop) return;
    final list = [
      for (final s in subscriptions)
        if (s.expire != null)
          (s.id, s.title, s.expire!, renewUrlFor(s.webPageUrl, s.supportUrl)),
    ];
    final sig = '${L10n.lang}:${list.map((e) => '${e.$1}|${e.$2}|${e.$3.millisecondsSinceEpoch}|${e.$4}').join(';')}';
    if (sig == _expirySig) return;
    _expirySig = sig;
    unawaited(AndroidSystem.scheduleExpiry(list));
  }

  void updateSettings(void Function(AppSettings s) change) {
    change(settings);
    _save();
    if (Platform.isAndroid) {
      unawaited(AndroidSystem.setBootConnect(settings.bootConnect));
    }
    notifyListeners();
  }

  // ───────────────────────────── подключение ─────────────────────────────

  /// Kill switch сработал (Windows): VPN упал, интернет заблокирован.
  bool get blocked => core.blocked;

  /// Реальная задержка через туннель после подключения.
  int? liveLatency;

  /// Идёт проверка трафика через туннель (первый запрос через сервер).
  /// Пока она не закончилась, главная пишет «Проверка…», а не «Подключено».
  bool latencyChecking = false;

  /// Подключено, но трафик ещё не проверен.
  bool get checking => state == ConnState.connected && latencyChecking;

  /// Подключено, но сервер не ответил на проверку.
  bool get noTraffic =>
      state == ConnState.connected && !latencyChecking && liveLatency == -1;

  /// Подключиться не удалось: «Ошибка» на главной и кнопка «Повторить».
  bool get failed => state == ConnState.disconnected && lastError != null;

  Future<void> measureLatency({bool afterConnect = false}) async {
    final s = selected;
    if (s == null || state != ConnState.connected) {
      latencyChecking = false;
      return;
    }
    liveLatency = null;
    latencyChecking = true;
    notifyListeners();
    try {
      liveLatency = await core.connectedDelay(s);
    } catch (_) {
      liveLatency = -1;
    } finally {
      latencyChecking = false;
    }
    notifyListeners();
    core.note(liveLatency != null && liveLatency! > 0
        ? (settings.autoMode
            ? tr('Режим «Авто»: трафик идёт, задержка {0} мс', [liveLatency])
            : tr('Трафик через «{0}» идёт, задержка {1} мс', [s.cleanName, liveLatency]))
        : tr('Через «{0}» трафик не проходит — сервер не ответил', [s.cleanName]));
    if (afterConnect && liveLatency == -1) await _failover(s);
    if (afterConnect && (liveLatency ?? -1) > 0) unawaited(checkExit());
  }

  // ───────────────────── IP выхода и тест скорости ─────────────────────

  /// Под каким IP и страной сайты видят пользователя сейчас.
  ExitInfo? exitInfo;
  bool exitChecking = false;

  /// Предупреждение: сайты видят российский IP, хотя сервер не в России —
  /// трафик идёт мимо VPN.
  String? exitWarning;

  /// Результат последнего теста скорости (Мбит/с) и текущее значение во
  /// время замера.
  double? speedMbps;
  double? speedLive;
  bool speedTesting = false;

  Future<void> checkExit() async {
    final proxy = state == ConnState.connected ? core.activeProxy : null;
    if (proxy == null || exitChecking) return;
    exitChecking = true;
    notifyListeners();
    final r = await NetProbe.exitInfo(proxy);
    exitChecking = false;
    if (state == ConnState.connected && r != null) {
      exitInfo = r;
      core.note(tr('IP выхода: {0}{1}', [r.ip, r.country.isEmpty ? '' : ' (${r.country})']));
      final serverCc = selected?.countryCode?.toUpperCase();
      exitWarning = r.country == 'RU' && serverCc != 'RU'
          ? tr('Сайты видят ваш российский IP — трафик идёт мимо VPN. Нажмите, чтобы переподключиться')
          : null;
      // Режим TUN: проверяем ещё и обычный путь системы, а не только вход
      // ядра — туннель мог не перехватить трафик компьютера.
      if (exitWarning == null && core.tunActive && serverCc != 'RU') {
        final sys = await NetProbe.exitInfo(null);
        if (state == ConnState.connected && sys != null && sys.country == 'RU') {
          exitWarning = tr('Режим TUN не перехватывает трафик: программы выходят в сеть с российским IP. Нажмите, чтобы переподключиться');
        }
      }
      if (exitWarning != null) core.note(tr('Внимание: трафик идёт мимо VPN'));
    }
    notifyListeners();
  }

  /// Тест скорости загрузки через текущий сервер. Возвращает текст ошибки
  /// или null при успехе.
  /// Проверка скорости всех серверов по очереди (ПК): для каждого —
  /// временное ядро и загрузка тестового файла. Текущее подключение не
  /// трогается. (прогресс, всего) или null, если проверка не идёт.
  (int, int)? speedAllProgress;

  bool get canSpeedAll => isDesktop;

  bool _speedStop = false;

  /// Повторное нажатие во время проверки — остановить её.
  Future<void> speedTestAll() async {
    if (!canSpeedAll) return;
    if (speedAllProgress != null) {
      _speedStop = true;
      return;
    }
    _speedStop = false;
    final list = servers.where((s) => (s.ping ?? 0) >= 0).take(30).toList();
    if (list.isEmpty) return;
    speedAllProgress = (0, list.length);
    notifyListeners();
    var done = 0;
    for (final s in list) {
      if (_speedStop) break;
      try {
        final r = await core.viaTunnel(
            s,
            _configFor(s),
            (proxy) => NetProbe.downloadSpeed(proxy,
                limit: const Duration(seconds: 5)));
        s.mbps = r ?? 0;
      } catch (_) {
        s.mbps = 0;
      }
      if ((s.mbps ?? 0) > 0) {
        serverBook.of(s.aliasKey).mbps = s.mbps;
        _saveBookSoon();
      }
      done++;
      speedAllProgress = (done, list.length);
      notifyListeners();
    }
    speedAllProgress = null;
    notifyListeners();
  }

  Future<String?> runSpeedTest() async {
    final proxy = state == ConnState.connected ? core.activeProxy : null;
    if (proxy == null) return tr('Сначала подключитесь');
    if (speedTesting) return null;
    speedTesting = true;
    speedLive = 0;
    notifyListeners();
    var last = DateTime.now();
    final r = await NetProbe.downloadSpeed(proxy, onProgress: (v) {
      speedLive = v;
      final now = DateTime.now();
      if (now.difference(last).inMilliseconds >= 250) {
        last = now;
        notifyListeners();
      }
    });
    speedTesting = false;
    speedLive = null;
    if (state == ConnState.connected && r != null) {
      speedMbps = r;
      core.note(tr('Тест скорости: {0} Мбит/с через «{1}»', [r.toStringAsFixed(1), selected?.cleanName ?? '—']));
    }
    notifyListeners();
    if (state != ConnState.connected) return tr('Соединение прервалось');
    return r == null ? tr('Не удалось измерить скорость') : null;
  }

  /// Серверы, уже опробованные в текущей попытке подключения.
  final Set<String> _failoverTried = {};
  String? failoverNote;

  /// Сервер подключился, но трафик не идёт — пробуем следующие
  /// по задержке (до 3 штук), если включено «Автовыбор при сбое».
  Future<void> _failover(ServerProfile bad) async {
    if (!settings.autoFailover || settings.autoMode || core.blocked) return;
    _failoverTried.add(bad.id);
    if (_failoverTried.length > 3) {
      failoverNote = null;
      lastError = tr('Ни один сервер не отвечает — проверьте интернет или подписку');
      _guard.userDisconnect();
      reconnectNote = null;
      notifyListeners();
      return;
    }
    final candidates = servers
        .where((x) => !_failoverTried.contains(x.id))
        .toList()
      ..sort((a, b) {
        int k(ServerProfile x) =>
            (x.ping == null || x.ping! < 0) ? 1 << 30 : x.ping!;
        return k(a).compareTo(k(b));
      });
    if (candidates.isEmpty) return;
    final next = candidates.first;
    failoverNote = tr('«{0}» не отвечает — переключаюсь на «{1}»', [bad.cleanName, next.cleanName]);
    notifyListeners();
    selectedId = next.id;
    _save();
    await _restartCore(keepFailover: true);
  }

  /// Перезапуск соединения при смене сервера или настроек. Ядро меняется
  /// «на месте»: на компьютере системный прокси всё время указывает на
  /// Nexus, на Android новый интерфейс VPN поднимается поверх старого —
  /// трафик не успевает выйти в сеть напрямую. iOS пока переподключается.
  Future<void> _restartCore({bool keepFailover = false}) async {
    if (state == ConnState.connected) {
      _endReason ??= EndReason.switched;
      if (core.swapsInPlace && !core.blocked) {
        // Смена на месте: «отключено» не придёт — закрываем сессию сами.
        _endSession(_endReason!);
        _endReason = null;
        sessions.begin(_sessionName);
      }
    }
    if (!core.swapsInPlace || core.blocked) {
      await _guard.serial(() => core.disconnect());
      await Future.delayed(const Duration(milliseconds: 400));
    }
    await connect(keepFailover: keepFailover, force: !keepFailover);
  }

  // ───────────── стабильность: автопереподключение и проверка канала ─────────────

  /// Пользователь хочет быть подключённым (нажал «Подключить» и не нажимал «Отключить»).
  bool get _wantConnected => _guard.wantConnected;

  /// Очередь операций с ядром и намерение пользователя (NET-11).
  final _guard = ConnectionGuard();

  /// Сервер сменили, пока шло подключение: после него переподключаемся.
  bool _reselect = false;
  int _retry = 0;
  Timer? _retryTimer, _healthTimer;
  int _healthFails = 0;
  String? reconnectNote;

  /// Соединение оборвалось само (система закрыла VPN, упало ядро, пропала сеть) —
  /// переподключаемся с нарастающей паузой: 2, 5, 10, 20, 30 с, дальше каждые 30 с.
  void _scheduleReconnect() {
    if (!_wantConnected || !settings.autoReconnect || core.blocked) return;
    _retryTimer?.cancel();
    const steps = [2, 5, 10, 20, 30];
    final sec = steps[_retry.clamp(0, steps.length - 1)];
    _retry++;
    reconnectNote = tr('Связь пропала — переподключаюсь (попытка {0})…', [_retry]);
    notifyListeners();
    _retryTimer = Timer(Duration(seconds: sec), () async {
      if (!_wantConnected || state != ConnState.disconnected) return;
      // Сети нет совсем (самолёт, подвал, метро) — не тратим попытки и
      // батарею: ждём, пока появится, и сразу подключаемся.
      if ((await _networkSignature()).isEmpty) {
        _retry = 0;
        reconnectNote = tr('Нет сети — подключусь, как только появится интернет');
        notifyListeners();
        _waitNetwork();
        return;
      }
      // Сервер так и не подключился за 4 попытки, а сеть есть —
      // не крутим бесконечно: другой сервер или понятная ошибка.
      final s = selected;
      if (_retry >= 4 && s != null &&
          (await _networkSignature()).isNotEmpty) {
        _retry = 0;
        reconnectNote = null;
        if (settings.autoFailover && servers.length > 1) {
          await _failover(s);
        } else {
          _guard.userDisconnect();
          lastError = tr('Не удаётся подключиться к «{0}». Попробуйте другой сервер', [s.cleanName]);
          notifyListeners();
        }
        return;
      }
      // Android: VPN забрало другое приложение — не воюем с ним и не
      // выскакиваем системным окном разрешения поверх других программ.
      if (!isDesktop &&
          settings.androidVpnMode &&
          !await AndroidSystem.vpnPrepared()) {
        _guard.userDisconnect();
        reconnectNote = null;
        _endReason = EndReason.system;
        lastError = tr('VPN включён в другом приложении — Nexus отключился. Нажмите «Подключить», чтобы вернуть его');
        notifyListeners();
        return;
      }
      await connect(keepFailover: true, auto: true);
    });
  }

  /// Ждёт появления сети (проверка раз в 5 с) и переподключается.
  void _waitNetwork() {
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 5), () async {
      if (!_wantConnected || state != ConnState.disconnected) return;
      if ((await _networkSignature()).isEmpty) return _waitNetwork();
      reconnectNote = tr('Сеть появилась — подключаюсь…');
      notifyListeners();
      await connect(keepFailover: true, auto: true);
    });
  }

  /// Автозамер задержек после запуска. Пока идёт подключение (или оно
  /// случилось только что) — ждём: иначе замер совпадает с рукопожатием
  /// и показывает 300+ мс вместо настоящих 100.
  void _autoPing(int attempt) {
    if (!windowVisible || pingingAll || servers.isEmpty) return;
    if (servers.length > 40 || servers.any((s) => s.ping != null)) return;
    final busy = state == ConnState.connecting ||
        state == ConnState.disconnecting ||
        (connectedAt != null &&
            DateTime.now().difference(connectedAt!) <
                const Duration(seconds: 10));
    if (busy) {
      if (attempt < 12) {
        _startPing = Timer(const Duration(seconds: 5), () => _autoPing(attempt + 1));
      }
      return;
    }
    unawaited(pingAll());
  }

  /// Проверка канала: раз в 45 с запрос через туннель. Провал — повтор через
  /// 10 с; второй провал — переподключение; если и после него трафика нет —
  /// следующий сервер. Смена сети (Wi-Fi ↔ мобильный) — проверка сразу.
  Timer? _netTimer;
  String? _netSig;

  /// Когда последний раз сменилась сеть (Wi-Fi ↔ мобильная).
  DateTime? _netChangedAt;
  DateTime _lastNetTick = DateTime.now();
  Timer? _connectGuard;

  /// Итог последней сессии («1 ч 12 мин · ↓ 1.2 ГБ · ↑ 80 МБ»).
  String? lastSession;

  /// Android: включена экономия батареи для Nexus — система может рвать VPN.
  bool batteryRestricted = false;

  /// Пора показать уведомление про батарею: подключены, ограничение есть,
  /// а прошлое уведомление было больше 3 дней назад.
  bool get batteryHintDue =>
      !isDesktop &&
      !isTv &&
      batteryRestricted &&
      settings.autoReconnect &&
      state == ConnState.connected &&
      DateTime.now().millisecondsSinceEpoch -
              (_prefs.getInt('batteryHintAt') ?? 0) >
          const Duration(days: 3).inMilliseconds;

  void markBatteryHintShown() {
    _prefs.setInt('batteryHintAt', DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> refreshBattery() async {
    if (isDesktop) return;
    final restricted = !(await AndroidSystem.isIgnoringBattery());
    if (restricted != batteryRestricted) {
      batteryRestricted = restricted;
      notifyListeners();
    }
  }

  /// Переподключений подряд без восстановления трафика (сбрасывается
  /// только успешной проверкой, а не новым подключением).
  int _deadReconnects = 0;

  void _startHealth() {
    _healthTimer?.cancel();
    _netTimer?.cancel();
    _healthFails = 0;
    // Канал проверяется всегда: «Подключено» не должно висеть при мёртвом
    // сервере. Без «Держать соединение» Nexus только сообщает о сбое.
    _scheduleHealth(const Duration(seconds: 45));
    if (!settings.autoReconnect) return;
    _networkSignature().then((v) => _netSig = v);
    _lastNetTick = DateTime.now();
    var tick = 0;
    _netTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (state != ConnState.connected) return;
      // Приложение свёрнуто — сеть проверяем раз в 30 с, а не 10: меньше
      // будим процессор; смену сети на Android ловит и сама служба VPN.
      if (!windowVisible && (tick++ % 3) != 0) {
        _lastNetTick = DateTime.now();
        return;
      }
      // Большой разрыв между тиками — компьютер/телефон спал: проверяем канал.
      final now = DateTime.now();
      final slept = now.difference(_lastNetTick).inSeconds > 40;
      _lastNetTick = now;
      if (slept) {
        _scheduleHealth(const Duration(seconds: 3));
        return;
      }
      final sig = await _networkSignature();
      if (sig.isEmpty) return;
      final changed = _netSig != null && _netSig!.isNotEmpty && sig != _netSig;
      _netSig = sig;
      if (changed) {
        _netChangedAt = DateTime.now();
        _scheduleHealth(const Duration(seconds: 2));
      }
    });
  }

  void _stopHealth() {
    _healthTimer?.cancel();
    _netTimer?.cancel();
  }

  void _scheduleHealth(Duration d) {
    _healthTimer?.cancel();
    _healthTimer = Timer(d, _healthCheck);
  }

  bool _healthBusy = false;

  /// Проверки не идут параллельно: смена сети во время идущей проверки
  /// иначе запускала бы вторую, и обе переподключали бы соединение.
  Future<void> _healthCheck() async {
    if (_healthBusy) {
      _scheduleHealth(const Duration(seconds: 3));
      return;
    }
    _healthBusy = true;
    try {
      await _healthCheckNow();
    } finally {
      _healthBusy = false;
    }
  }

  Future<void> _healthCheckNow() async {
    final s = selected;
    if (state != ConnState.connected) return;
    if (s == null || core.blocked) {
      _scheduleHealth(const Duration(seconds: 45));
      return;
    }
    final d = await core.connectedDelay(s);
    if (state != ConnState.connected) return;
    if (!settings.autoMode) _noteLatency(s, d);
    if (d <= 0) core.note(tr('Проверка канала: «{0}» не ответил', [s.cleanName]));
    if (d > 0) {
      sessions.notePing(d);
      _healthFails = 0;
      _deadReconnects = 0;
      liveLatency = d;
      if (reconnectNote != null) reconnectNote = null;
      notifyListeners();
      _scheduleHealth(const Duration(seconds: 45));
      return;
    }
    // Нет ни одной сети — ждём её, сервер не виноват.
    if ((await _networkSignature()).isEmpty) {
      _scheduleHealth(const Duration(seconds: 10));
      return;
    }
    _healthFails++;
    if (!settings.autoReconnect) {
      if (_healthFails >= 2) {
        liveLatency = -1;
        reconnectNote = tr('Сервер не отвечает — трафик не идёт. Выберите другой сервер');
        notifyListeners();
      }
      _scheduleHealth(Duration(seconds: _healthFails >= 2 ? 45 : 10));
      return;
    }
    // Только что сменилась сеть, а канал молчит — старые соединения ядра
    // остались на прежней сети. Не ждём повторной проверки, сразу
    // переподключаемся: связь возвращается на ~10 с быстрее.
    final netJustChanged = _netChangedAt != null &&
        DateTime.now().difference(_netChangedAt!) < const Duration(seconds: 30);
    if (netJustChanged && _healthFails == 1 && _deadReconnects == 0) {
      _healthFails = 0;
      _netChangedAt = null;
      _deadReconnects++;
      _endReason = EndReason.network;
      reconnectNote = tr('Сеть сменилась — переподключаюсь…');
      notifyListeners();
      await reconnect();
      return;
    }
    if (_healthFails == 1) {
      _scheduleHealth(const Duration(seconds: 10));
      return;
    }
    _healthFails = 0;
    serverBook.of(s.aliasKey).drops++;
    _saveBookSoon();
    if (_deadReconnects == 0 || !settings.autoFailover || settings.autoMode) {
      _deadReconnects++;
      _endReason = EndReason.server;
      reconnectNote = tr('Канал не отвечает — переподключаюсь…');
      notifyListeners();
      await reconnect();
    } else {
      _deadReconnects = 0;
      _endReason = EndReason.server;
      await _failover(s);
    }
  }

  /// «Отпечаток» сетей устройства: меняется при переключении Wi-Fi/мобильной
  /// сети. Учитываем только IPv4 и пропускаем туннели (свой VPN и чужие).
  Future<String> _networkSignature() async {
    try {
      final list = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      final parts = <String>[];
      for (final i in list) {
        final n = i.name.toLowerCase();
        if (n.startsWith('tun') ||
            n.startsWith('utun') ||
            n.startsWith('nexus') ||
            n.startsWith('ppp') ||
            n.contains('wintun') ||
            n.contains('wireguard') ||
            n.contains('vpn')) {
          continue;
        }
        for (final a in i.addresses) {
          // 172.19.0.x — адрес TUN самого Nexus.
          if (!a.isLinkLocal && !a.address.startsWith('172.19.0.')) {
            parts.add('${i.name}=${a.address}');
          }
        }
      }
      parts.sort();
      return parts.join(',');
    } catch (_) {
      return 'unknown';
    }
  }

  void _onCoreState(ConnState s) {
    // VPN подняли плиткой или виджетом, пока Nexus был закрыт: держим его
    // так же, как после нажатия «Подключить».
    if (s == ConnState.connected &&
        (state == ConnState.disconnected || state == ConnState.disconnecting) &&
        !_wantConnected) {
      if (!_guard.adoptExternal()) {
        // Запоздавший ответ на отменённое подключение: человек уже нажал
        // «Отключить» — останавливаем ядро, а не показываем «Подключено».
        core.note(tr('Подключение отменено — останавливаю ядро'));
        unawaited(_guard.serial(() => core.disconnect()).catchError((_) {}));
        return;
      }
    }
    if (s == ConnState.connected && _reselect) {
      _reselect = false;
      Future.microtask(_restartCore);
    }
    if (s != ConnState.connecting) _connectGuard?.cancel();
    if (s == ConnState.connected) unawaited(refreshBattery());
    if (s == ConnState.connected && state != ConnState.connected) {
      unawaited(_refreshOnConnect());
    }
    if (s == ConnState.disconnected && sessions.running) {
      _endSession(_endReason ?? EndReason.dropped);
      _endReason = null;
    }
    if (s == ConnState.disconnected && connectedAt != null) {
      final d = DateTime.now().difference(connectedAt!);
      final st = statsNotifier.value;
      if (d.inSeconds >= 10) {
        lastSession = [
          _fmtDuration(d),
          if (st.download > 0) '↓ ${_fmtBytes(st.download)}',
          if (st.upload > 0) '↑ ${_fmtBytes(st.upload)}',
        ].join(' · ');
      }
    }
    if (s == ConnState.connected && state != ConnState.connected) {
      final cur = selected;
      if (cur != null && !settings.autoMode) {
        serverBook.of(cur.aliasKey).connOk++;
        _saveBookSoon();
      }
      if (!sessions.running) sessions.begin(_sessionName);
      _endReason = null;
      _retry = 0;
      reconnectNote = null;
      _startHealth();
    }
    if (s == ConnState.disconnected) {
      _stopHealth();
      if (_wantConnected && state != ConnState.disconnecting) {
        // Обрыв не по команде пользователя.
        Future.delayed(const Duration(seconds: 2), () {
          if (state == ConnState.disconnected) _scheduleReconnect();
        });
      }
    }
    if (s == ConnState.connected && state != ConnState.connected) {
      connectedAt = DateTime.now();
      latencyChecking = true;
      Future.delayed(const Duration(seconds: 1),
          () => measureLatency(afterConnect: true));
    }
    if (s != ConnState.connected) {
      liveLatency = null;
      latencyChecking = false;
      exitInfo = null;
      exitWarning = null;
      speedMbps = null;
    }
    if (s == ConnState.disconnected) {
      connectedAt = null;
      statsNotifier.value = const ConnStats();
      traffic.sessionEnded();
    }
    if (!isDesktop &&
        (s == ConnState.connected || s == ConnState.disconnected) &&
        s != state) {
      unawaited(AndroidSystem.setTileState(s == ConnState.connected,
          vpn: settings.androidVpnMode));
    }
    state = s;
    notifyListeners();
  }

  String _configFor(ServerProfile s) => buildXrayConfig(
        s,
        routing: settings.routing,
        desktop: isDesktop,
        lockLocalProxy: !isDesktop && settings.androidVpnMode,
        customProxy: settings.customProxy,
        customDirect: settings.customDirect,
        userRules: settings.rules,
        blockAds: settings.blockAds,
        antiBlock: settings.antiBlock,
        antiBlockFast: settings.antiBlockFast,
        socksAccount: socksAccount,
        appsProxy: settings.appsProxy,
        appsDirect: settings.appsDirect,
        dns: settings.dns,
      );

  /// Серверы для режима «Авто»: подписка выбранного сервера (или все
  /// добавленные вручную), без заведомо мёртвых, от быстрых к медленным.
  /// Ядро периодически проверяет каждый сервер пула, а это трафик и
  /// батарея: на телефоне — до 6 серверов раз в 5 минут (≈15 МБ в сутки),
  /// на ПК — до 10 раз в 2 минуты.
  List<ServerProfile> autoPool([ServerProfile? around]) {
    final s = around ?? selected;
    if (s == null) return const [];
    final excluded = settings.autoExclude.toSet();
    final profile = pickProfile;
    final allowNaive = isDesktop && !settings.windowsTun;
    // Оценка учитывает историю и профиль выбора. Считаем её один раз
    // на сервер, чтобы сортировка не пересчитывала историю на каждом сравнении.
    final ranked = [
      for (final server in servers)
        if (server.subscriptionId == s.subscriptionId &&
            (server.ping == null || server.ping! > 0) &&
            !excluded.contains(server.aliasKey) &&
            (allowNaive || !isNaiveLink(server.link)))
          (server, scoreServer(server, serverBook.byKey[server.aliasKey], profile).total),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final pool = [for (final (server, _) in ranked.take(isDesktop ? 10 : 6)) server];
    return pool.isEmpty ? [s] : pool;
  }

  // ─────────────────── локальный прокси ───────────────────

  /// Windows: «логин:пароль» локального SOCKS-прокси или null (без пароля).
  String? get socksAccount => settings.socksAuth &&
          settings.socksUser.isNotEmpty &&
          // Android: только режим «прокси» — в режиме VPN SOCKS и так закрыт
          // случайным паролем.
          (isDesktop || !settings.androidVpnMode)
      ? '${settings.socksUser}:${settings.socksPass}'
      : null;

  /// Включает или выключает пароль на локальном SOCKS (Windows).
  Future<void> setSocksAuth(bool on) async {
    updateSettings((s) {
      s.socksAuth = on;
      if (on && s.socksUser.isEmpty) {
        final r = math.Random.secure();
        String tok(int n) => List.generate(
            n, (_) => 'abcdefghijkmnpqrstuvwxyz23456789'[r.nextInt(32)]).join();
        s.socksUser = 'nexus';
        s.socksPass = tok(16);
      }
    });
    await reconnectIfActive();
  }

  /// Пул, с которым запущено текущее соединение «Авто» (nx-0, nx-1…).
  List<ServerProfile> activeAutoPool = const [];

  /// Режим «Авто»: через какой сервер идёт трафик сейчас и его задержка
  /// (по проверке ядра). null — неизвестно.
  (ServerProfile, int)? get autoCurrent {
    if (!settings.autoMode || state != ConnState.connected) return null;
    (ServerProfile, int)? best;
    core.autoStatus.forEach((tag, ms) {
      final i = int.tryParse(tag.replaceFirst(kAutoPrefix, ''));
      if (ms <= 0 || i == null || i >= activeAutoPool.length) return;
      if (best == null || ms < best!.$2) best = (activeAutoPool[i], ms);
    });
    return best;
  }

  String _autoConfig(ServerProfile s) => buildAutoConfig(
        activeAutoPool = autoPool(s),
        probeInterval: isDesktop ? '2m' : '5m',
        routing: settings.routing,
        desktop: isDesktop,
        lockLocalProxy: !isDesktop && settings.androidVpnMode,
        customProxy: settings.customProxy,
        customDirect: settings.customDirect,
        userRules: settings.rules,
        blockAds: settings.blockAds,
        antiBlock: settings.antiBlock,
        antiBlockFast: settings.antiBlockFast,
        socksAccount: socksAccount,
        appsProxy: settings.appsProxy,
        appsDirect: settings.appsDirect,
        dns: settings.dns,
      );

  Future<void> toggle() async {
    if (state == ConnState.connected || state == ConnState.connecting) {
      await disconnect();
    } else {
      await connect();
    }
  }

  bool _askedNotifications = false;

  /// Подключение уже идёт — повторные нажатия (кнопка, плитка, трей,
  /// автоподключение при запуске) не запускают ядро второй раз. Внутренние
  /// переподключения и смена сервера при сбое проходят всегда.
  bool _connectBusy = false;

  Future<void> connect(
      {bool keepFailover = false, bool auto = false, bool force = false}) async {
    final internal = keepFailover || auto || force;
    if (!internal && (_connectBusy || state == ConnState.connecting)) return;
    _connectBusy = true;
    try {
      await _connect(keepFailover: keepFailover, auto: auto);
    } finally {
      _connectBusy = false;
    }
  }

  Future<void> _connect({required bool keepFailover, required bool auto}) async {
    final gen = _guard.beginConnect();
    _reselect = false;
    if (!auto) {
      _retry = 0;
      _retryTimer?.cancel();
    }
    if (!keepFailover) {
      _failoverTried.clear();
      failoverNote = null;
    }
    if (!isDesktop && !_askedNotifications) {
      _askedNotifications = true;
      await AndroidSystem.requestNotifications();
    }
    final s = selected;
    if (s == null) {
      lastError = tr('Сначала добавьте подписку или сервер');
      notifyListeners();
      return;
    }
    lastError = null;
    lastSession = null;
    state = ConnState.connecting;
    notifyListeners();
    // Подключение «зависло» (нет ответа от ядра или системы) — не ждём вечно.
    _connectGuard?.cancel();
    _connectGuard = Timer(const Duration(seconds: 30), () async {
      if (state != ConnState.connecting) return;
      if (!settings.autoReconnect) {
        lastError = tr('Не удалось подключиться за 30 секунд');
      }
      try {
        await core.disconnect();
      } catch (_) {}
      // Ядро промолчало — выходим из «Подключение…» сами.
      if (state == ConnState.connecting) _onCoreState(ConnState.disconnected);
    });
    try {
      final remark = settings.autoMode ? tr('Nexus · Авто') : s.cleanName;
      final config = settings.autoMode ? _autoConfig(s) : _configFor(s);
      await _guard.serial(() async {
        // Пока ждали очереди, человек нажал «Отключить» или начал новую
        // попытку — эту не запускаем вовсе.
        if (!_guard.isCurrent(gen)) return;
        await core.connect(remark: remark, config: config, settings: settings);
      });
      if (!_guard.isCurrent(gen) && !_wantConnected) {
        // Отменили, пока ядро поднималось: останавливаем его.
        await _guard.serial(() => core.disconnect()).catchError((_) {});
      }
    } catch (e) {
      // Ошибка устаревшей попытки — уже не важна.
      if (!_guard.isCurrent(gen)) return;
      if (!settings.autoMode) {
        serverBook.of(s.aliasKey).connFail++;
        _saveBookSoon();
      }
      state = ConnState.disconnected;
      if (auto) {
        _scheduleReconnect();
      } else {
        lastError = _msg(e);
      }
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _guard.userDisconnect();
    _endReason ??= EndReason.user;
    _reselect = false;
    _connectGuard?.cancel();
    _retryTimer?.cancel();
    _stopHealth();
    _deadReconnects = 0;
    reconnectNote = null;
    state = ConnState.disconnecting;
    notifyListeners();
    try {
      // Не в очередь: если подключение зависло (окно разрешения, сеть),
      // «Отключить» должно сработать сразу. Подключение, закончившееся
      // позже, увидит, что устарело, и остановит ядро само.
      await core.disconnect();
    } catch (e) {
      lastError = _msg(e);
    }
    // На Android статус придёт из сервиса; на всякий случай выставляем сами.
    await Future.delayed(const Duration(milliseconds: 600));
    if (state == ConnState.disconnecting) _onCoreState(ConnState.disconnected);
  }

  /// Выбор сервера; при активном соединении — переподключение.
  /// Явный выбор сервера выключает режим «Авто» (возвращает true, если
  /// он был включён).
  Future<bool> select(ServerProfile s) async {
    final wasAuto = settings.autoMode;
    if (wasAuto) settings.autoMode = false;
    if (selectedId == s.id && !wasAuto) return false;
    selectedId = s.id;
    _save();
    notifyListeners();
    if (state == ConnState.connected) {
      await _restartCore();
    } else if (state == ConnState.connecting) {
      // Подключение к прошлому серверу уже идёт — после него переключимся.
      _reselect = true;
    }
    return wasAuto;
  }

  /// Язык интерфейса ('ru'/'en') — интерфейс пересобирается только при его смене.
  final language = ValueNotifier<String>(L10n.lang);

  /// Светлая тема сейчас (интерфейс перестраивается при смене).
  /// Оформление: 'dark', 'light' или 'season' — смена пересобирает интерфейс.
  final themeLook = ValueNotifier<String>('dark');

  /// Применяет оформление из настроек (и системную тему для «Как в системе»).
  void applyTheme() {
    final light = switch (settings.theme) {
      'light' => true,
      'system' =>
        PlatformDispatcher.instance.platformBrightness == Brightness.light,
      _ => false,
    };
    NX.light = light;
    NX.season = !light && !settings.seasonOff && Season.running;
    themeLook.value = light ? 'light' : NX.season ? 'season' : 'dark';
    if (!isDesktop) {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: NX.bg,
        systemNavigationBarIconBrightness:
            light ? Brightness.dark : Brightness.light,
      ));
    }
  }

  void setTheme(String v) {
    updateSettings((s) => s.theme = v);
    applyTheme();
  }

  /// Включает или выключает сезонное оформление.
  void setSeason(bool on) {
    updateSettings((s) => s.seasonOff = !on);
    applyTheme();
  }

  /// Язык интерфейса: 'system', 'ru' или 'en'.
  void setLanguage(String v) {
    L10n.apply(v, PlatformDispatcher.instance.locale.languageCode);
    updateSettings((s) => s.language = v);
    language.value = L10n.lang;
    if (!isDesktop) {
      unawaited(AndroidSystem.setTileState(state == ConnState.connected,
          vpn: settings.androidVpnMode));
      unawaited(AndroidSystem.setShortcuts());
    }
  }

  /// Ярлык на значке приложения: «Подключить» или «Режим Авто».
  /// («Проверка связи» открывает экран — это делает интерфейс.)
  Future<void> runShortcut(String id) async {
    // Ждём запуска приложения, но не дольше 15 с.
    for (var i = 0; !ready && i < 150; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (!ready) return;
    if (id == 'auto' && !settings.autoMode && selected != null) {
      await setAutoMode(true);
    }
    if ((id == 'connect' || id == 'auto') &&
        state == ConnState.disconnected &&
        selected != null) {
      await connect();
    }
  }

  bool isAutoExcluded(ServerProfile s) =>
      settings.autoExclude.contains(s.aliasKey);

  /// Не использовать сервер в режиме «Авто» (или вернуть его).
  Future<void> toggleAutoExclude(ServerProfile s) async {
    updateSettings((st) {
      st.autoExclude = isAutoExcluded(s)
          ? st.autoExclude.where((k) => k != s.aliasKey).toList()
          : [...st.autoExclude, s.aliasKey];
    });
    if (settings.autoMode) await reconnectIfActive();
  }

  /// Включает или выключает режим «Авто» и переподключается.
  Future<void> setAutoMode(bool on) async {
    updateSettings((s) => s.autoMode = on);
    if (on && servers.any((s) => s.ping == null)) {
      unawaited(pingMany(autoPool()));
    }
    await reconnectIfActive();
  }

  bool isFavorite(ServerProfile s) => settings.favorites.contains(s.favKey);

  void toggleFavorite(ServerProfile s) => updateSettings((st) {
        st.favorites = isFavorite(s)
            ? st.favorites.where((k) => k != s.favKey).toList()
            : [...st.favorites, s.favKey];
      });

  /// Полное переподключение (в том числе после срабатывания kill switch).
  Future<void> reconnect() => _restartCore();

  /// Перезапуск соединения после смены настроек маршрутизации.
  Future<void> reconnectIfActive() async {
    if (state != ConnState.connected) return;
    await _restartCore();
  }

  // ─────────────────────────────── пинг ───────────────────────────────

  /// Серверы, задержка которых измеряется прямо сейчас.
  final Set<String> pinging = {};
  Timer? _notifyTimer;

  /// При сотнях замеров перерисовываем экран не на каждый результат,
  /// а не чаще 4 раз в секунду.
  void _notifySoon() {
    if (_notifyTimer?.isActive ?? false) return;
    _notifyTimer = Timer(const Duration(milliseconds: 250), notifyListeners);
  }

  Future<void> pingAll() {
    return _allPings ??= Future<void>.microtask(() async {
      try {
        await pingMany(servers);
      } finally {
        _allPings = null;
        notifyListeners();
      }
    });
  }

  /// Проверка группы серверов (например, одной подписки).
  Future<void> pingMany(Iterable<ServerProfile> list) async {
    final queue = <ServerProfile>[];
    for (final s in list) {
      if (!pinging.add(s.id)) continue;
      s.ping = null;
      queue.add(s);
    }
    if (queue.isEmpty) return;
    _pingTotal += queue.length;
    notifyListeners();

    final pending = {for (final server in queue) server.id};
    void finish(ServerProfile server, int delay) {
      server.ping = delay;
      _noteLatency(server, delay);
      pending.remove(server.id);
      pinging.remove(server.id);
      _pingDone++;
      _notifySoon();
    }

    try {
      // ПК: одно ядро на 24 сервера. Не вышло — меряем по одному.
      final remaining = <ServerProfile>[];
      if (isDesktop && queue.length > 2) {
        for (var start = 0; start < queue.length; start += 24) {
          final chunk = queue.sublist(start, math.min(start + 24, queue.length));
          Map<String, int>? delays;
          try {
            delays = await core.pingBatch(chunk, _configFor);
          } catch (_) {
            // Ошибка пакетного замера не отменяет индивидуальные проверки.
          }
          for (final server in chunk) {
            final delay = delays?[server.id];
            if (delay == null) {
              remaining.add(server);
            } else {
              finish(server, delay);
            }
          }
        }
      } else {
        remaining.addAll(queue);
      }

      var next = 0;
      Future<void> worker() async {
        while (next < remaining.length) {
          final server = remaining[next++];
          var delay = -1;
          try {
            delay = await core.ping(server, _configFor(server));
          } catch (_) {}
          finish(server, delay);
        }
      }

      final workers = math.min(isDesktop ? 4 : 5, remaining.length);
      await Future.wait(List.generate(workers, (_) => worker()));
    } finally {
      pinging.removeAll(pending);
      _pingDone += pending.length;
      if (_pingDone == _pingTotal) {
        _pingDone = 0;
        _pingTotal = 0;
      }
      _notifyTimer?.cancel();
      notifyListeners();
    }
  }

  int _pingDone = 0;
  int _pingTotal = 0;

  /// Прогресс массовой проверки: (готово, всего); null — не идёт.
  (int, int)? get pingProgress =>
      _pingTotal == 0 ? null : (_pingDone, _pingTotal);

  /// Своё название сервера («» — вернуть исходное).
  void renameServer(ServerProfile s, String name) {
    final n = name.trim();
    if (n.isEmpty) {
      settings.aliases.remove(s.aliasKey);
    } else {
      settings.aliases[s.aliasKey] = n.length > 40 ? n.substring(0, 40) : n;
    }
    _applyAliases();
    _save();
    notifyListeners();
  }

  void _applyAliases() {
    for (final s in servers) {
      s.alias = settings.aliases[s.aliasKey];
    }
  }

  Future<void> pingOne(ServerProfile s) async {
    if (pinging.contains(s.id)) return;
    pinging.add(s.id);
    s.ping = null;
    notifyListeners();
    try {
      s.ping = await core.ping(s, _configFor(s));
    } catch (_) {
      s.ping = -1;
    }
    _noteLatency(s, s.ping);
    pinging.remove(s.id);
    notifyListeners();
  }



  /// Выбирает сервер с минимальной задержкой.
  /// «Лучший сервер»: свежий замер всех, затем оценка по истории и
  /// профилю выбора (не только по задержке). Почему выбран — [lastPick].
  Future<void> selectFastest() async {
    await pingAll();
    final best = pickBest(servers, serverBook, pickProfile,
        favorites: settings.favorites.toSet());
    lastPick = best;
    if (best != null) await select(best.$1);
    notifyListeners();
  }

  // ─────────────────────────── добавление ───────────────────────────

  /// Универсальный импорт: ссылка на подписку, ссылка на сервер,
  /// список ссылок или base64-блок. Возвращает текст результата.
  Future<String> importText(String raw) async {
    var text = raw.trim();
    if (text.isEmpty) throw Exception(tr('Пусто — вставьте ссылку'));
    // «Открыть в Happ / Hiddify / v2rayNG…» — берём ссылку изнутри.
    if (text.toLowerCase().startsWith('happ://crypt')) {
      throw Exception(tr('Это зашифрованная ссылка Happ — её открывает только Happ. Попросите у сервиса обычную ссылку подписки'));
    }
    text = unwrapForeignLink(text) ?? text;

    if (isHttpUrl(text) && !text.contains('\n')) {
      final sub = await addSubscription(text);
      return tr('Подписка «{0}» добавлена: {1} серв.', [sub.title, serversOf(sub.id).length]);
    }
    // Несколько ссылок подписок (перенос после переустановки).
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length > 1 && lines.every(isHttpUrl)) {
      var ok = 0;
      for (final l in lines.take(50)) {
        try {
          await addSubscription(l);
          ok++;
        } catch (_) {}
      }
      if (ok == 0) throw Exception(tr('Не удалось загрузить ни одну подписку'));
      return tr('Добавлено подписок: {0} из {1}', [ok, lines.length]);
    }

    final links = extractLinks(text);
    if (links.isEmpty) {
      throw Exception(tr('Не найдено ни одной поддерживаемой ссылки'));
    }
    var added = 0;
    ServerProfile? first;
    final existingLinks = {for (final server in servers) server.link};
    for (final l in links) {
      if (!existingLinks.add(l)) continue;
      final p = profileFromLink(l);
      if (p != null) {
        servers.add(p);
        first ??= p;
        added++;
      }
    }
    if (added == 0) throw Exception(tr('Эти серверы уже добавлены'));
    if (selectedId == null && first != null) selectedId = first.id;
    _save();
    notifyListeners();
    return tr('Добавлено серверов: {0}', [added]);
  }

  /// Загрузка подписки. Если провайдер не пускает к её серверу напрямую
  /// (оборванное TLS-рукопожатие и т.п.) — пробуем через Nexus:
  /// через активное подключение, а без него — через временный туннель.
  Future<FetchResult> _fetchSub(Subscription sub) async {
    // Подписка без шифрования (http): провайдер видел бы ссылку и ключи.
    // Если VPN подключён — сначала загружаем её через туннель.
    final tunnel = state == ConnState.connected ? core.activeProxy : null;
    if (tunnel != null && sub.url.startsWith('http://')) {
      try {
        return await SubscriptionService.fetch(sub, proxy: tunnel);
      } catch (e) {
        if (!isTransportError(e)) rethrow;
      }
    }
    try {
      return await SubscriptionService.fetch(sub);
    } catch (e) {
      if (!isTransportError(e)) rethrow;
      Object last = e;
      // Основной адрес недоступен (заблокирован, упал) — пробуем запасные.
      // Адрес подписки не подменяем даже на время: параллельное сохранение
      // записало бы запасной адрес вместо основного.
      for (final m in sub.mirrors) {
        try {
          return await SubscriptionService.fetch(sub, url: m);
        } catch (e2) {
          if (!isTransportError(e2)) rethrow;
          last = e2;
        }
      }
      final via = state == ConnState.connected ? core.activeProxy : null;
      if (via != null) {
        try {
          return await SubscriptionService.fetch(sub, proxy: via);
        } catch (e2) {
          last = e2;
        }
      }
      // Временный туннель: сначала выбранный сервер, затем ещё пара.
      final cands = <ServerProfile>[
        if (selected != null) selected!,
        ...servers.where((x) => x.id != selectedId && (x.ping ?? 0) >= 0),
      ].take(3);
      for (final c in cands) {
        try {
          final r = await core.viaTunnel(c, _configFor(c),
              (proxy) => SubscriptionService.fetch(sub, proxy: proxy));
          if (r != null) return r;
        } catch (e3) {
          if (!isTransportError(e3)) rethrow;
          last = e3;
        }
      }
      throw Exception(transportErrorText(last));
    }
  }

  /// При каждом подключении и переподключении VPN обновляем подписки:
  /// подписку текущего сервера — не чаще раза в 2 минуты (чтобы не
  /// дёргать сервер при серии переподключений), остальные — раз в час.
  /// Загрузка идёт уже через туннель, так что блокировки ей не мешают.
  Future<void> _refreshOnConnect() async {
    if (!settings.autoUpdateOnStart || subscriptions.isEmpty) return;
    await Future.delayed(const Duration(seconds: 3));
    if (state != ConnState.connected) return;
    final mainId = selected?.subscriptionId;
    final now = DateTime.now();
    final list = [...subscriptions]
      ..sort((a, b) => (a.id == mainId ? 0 : 1).compareTo(b.id == mainId ? 0 : 1));
    for (final sub in list) {
      if (refreshing.contains(sub.id)) continue;
      final gap = sub.id == mainId
          ? const Duration(minutes: 2)
          : const Duration(hours: 1);
      final last = sub.updatedAt;
      if (last != null && now.difference(last) < gap) continue;
      final before = selected?.link;
      await refresh(sub, silent: true);
      // Ключ текущего сервера поменялся (панель выдала новый) —
      // переподключаемся уже с новыми настройками.
      if (sub.id == mainId &&
          state == ConnState.connected &&
          selected != null &&
          before != null &&
          !_sameLink(selected!.link, before)) {
        await reconnectIfActive();
        return;
      }
    }
  }

  /// Тот же сервер с теми же ключами? 3x-ui при каждой выдаче подписки
  /// подставляет случайный spx (путь маскировки Reality) — его и название
  /// не сравниваем, иначе каждое обновление вызывало бы переподключение.
  static bool _sameLink(String a, String b) {
    String norm(String l) {
      var x = l.split('#').first;
      x = x.replaceAllMapped(
          RegExp(r'([?&])spx=[^&]*&?'), (m) => m.group(1)!);
      return x.replaceAll(RegExp(r'[?&]$'), '');
    }

    return norm(a) == norm(b);
  }

  // ───────────────────────── отчёт для поддержки ─────────────────────────

  /// Результат последней «Проверки связи» — попадает в отчёт.
  String? lastDiagnostics;

  /// Сведения о приложении и соединении без ключей и токенов —
  /// чтобы клиент мог отправить их в поддержку одним сообщением.
  Future<String> supportReport() async {
    String d(DateTime? t) => t == null
        ? '—'
        : '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year} '
            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final st = settings;
    final s = selected;
    final b = StringBuffer()
      ..writeln('Nexus $appVersionLabel · ${platformName()} '
          '${Platform.operatingSystemVersion}')
      ..writeln('Xray: $coreVersion')
      ..writeln('Время: ${d(DateTime.now())}')
      ..writeln('Режим: ${st.routing.name}'
          '${isDesktop ? ' · TUN ${st.windowsTun ? 'вкл' : 'выкл'} · прокси ${st.windowsSystemProxy ? 'вкл' : 'выкл'}' : ' · VPN ${st.androidVpnMode ? 'вкл' : 'только прокси'}'}'
          ' · Авто ${st.autoMode ? 'вкл' : 'выкл'}'
          ' · маскировка ${st.antiBlock ? (st.antiBlockFast ? 'быстрая' : 'надёжная') : 'выкл'}'
          ' · реклама ${st.blockAds ? 'блок' : 'нет'}'
          ' · своих правил ${st.rules.length}'
          ' · SOCKS-пароль ${st.socksAuth ? 'вкл' : 'выкл'}'
          ' · исключено из «Авто» ${st.autoExclude.length}'
          ' · бета ${st.betaUpdates ? 'вкл' : 'выкл'}'
          '${isDesktop ? ' · программ ${st.appsProxy.length + st.appsDirect.length}' : ''}')
      ..writeln('Состояние: ${state.name}'
          '${liveLatency == null ? '' : ' · задержка $liveLatency мс'}'
          '${core.modeWarning == null ? '' : ' · ${core.modeWarning}'}')
      ..writeln(s == null
          ? 'Сервер: не выбран'
          : 'Сервер: ${s.cleanName} · ${s.protocol} ${s.transport} · ${s.host}:${s.port}'
              '${s.ping == null ? '' : ' · пинг ${s.ping}'}');
    if (lastError != null) b.writeln('Ошибка: $lastError');
    b.writeln('Подписки: ${subscriptions.length}');
    for (final x in subscriptions) {
      b.writeln('  · ${x.title} (${Uri.tryParse(x.url)?.host ?? '?'}): '
          'серверов ${serversOf(x.id).length}, '
          'трафик ${x.used ~/ (1 << 20)}/${x.total == 0 ? '∞' : x.total ~/ (1 << 20)} МБ, '
          'до ${d(x.expire)}, обновлена ${d(x.updatedAt)}'
          '${x.error == null ? '' : ' · не обновляется: ${x.error}'}');
    }
    if (lastDiagnostics != null) {
      b
        ..writeln('— проверка связи —')
        ..writeln(lastDiagnostics);
    }
    final logs = await core.fetchLogs();
    b.writeln('— журнал (последние строки) —');
    for (final l in logs.skip(logs.length > 80 ? logs.length - 80 : 0)) {
      b.writeln(l);
    }
    return redactSecrets(b.toString());
  }

  // ───────────────────────── резервная копия ─────────────────────────

  /// Подписки, свои серверы и настройки одной строкой, зашифрованной паролем.
  Future<String> exportBackup(String password) {
    final st = jsonDecode(settings.toJsonString()) as Map<String, dynamic>
      ..remove('lastCoreCheck')
      ..remove('lastAppCheck')
      ..remove('skippedBuild')
      // PIN привязан к устройству: копия с чужим PIN заперла бы Nexus.
      ..remove('pinHash');
    return Backup.encrypt({
      'v': 1,
      'subscriptions': [
        for (final x in subscriptions)
          {
            'url': x.url,
            'title': x.title,
            if (x.mirrors.isNotEmpty) 'mirrors': x.mirrors,
          },
      ],
      'servers': [
        for (final x in servers)
          if (x.subscriptionId == null) x.link,
      ],
      'settings': st,
    }, password);
  }

  /// Восстановление из резервной копии. Существующее не удаляется —
  /// добавляется недостающее. Возвращает текст результата.
  Future<String> importBackup(String text, String password) async {
    final j = await Backup.decrypt(text, password);
    var subs = 0, srv = 0;
    // Ограничения на случай испорченной или подсунутой копии.
    for (final e in (j['subscriptions'] as List? ?? const []).take(50)) {
      if (e is! Map) continue;
      final url = e['url'];
      if (url is! String || !isHttpUrl(url) || url.length > 2048) continue;
      if (subscriptions.any((x) => subKey(x.url) == subKey(url))) continue;
      final ms = cleanMirrors(
          (e['mirrors'] as List?)?.whereType<String>() ?? const [],
          except: url);
      try {
        await addSubscription(url, mirrors: ms);
      } catch (_) {
        // Нет связи с сервером подписки — сохраняем, загрузится позже.
        final t = e['title'];
        subscriptions.add(Subscription(
            id: newId(),
            url: url,
            mirrors: ms,
            title: t is String && t.isNotEmpty && t.length <= 80
                ? t
                : titleFromUrl(url)));
      }
      subs++;
    }
    for (final l in (j['servers'] as List? ?? const []).take(1000)) {
      if (l is! String || l.length > 8192 || servers.any((x) => x.link == l)) {
        continue;
      }
      final p = profileFromLink(l);
      if (p != null) {
        servers.add(p);
        srv++;
      }
    }
    final st = j['settings'];
    if (st is Map<String, dynamic>) {
      final cur = jsonDecode(settings.toJsonString()) as Map<String, dynamic>;
      for (final k in st.keys) {
        if (const [
          'lastCoreCheck', 'lastAppCheck', 'skippedBuild',
          // Привязано к конкретному устройству.
          'launchAtStartup', 'windowsTun', 'pinHash',
        ].contains(k)) {
          continue;
        }
        cur[k] = st[k];
      }
      settings = AppSettings.fromJsonString(jsonEncode(cur));
      _applyAliases();
    }
    if (selected == null && servers.isNotEmpty) selectedId = servers.first.id;
    _save();
    notifyListeners();
    return tr('Восстановлено: подписок {0}, серверов {1}, настройки', [subs, srv]);
  }

  static String subKey(String url) => subscriptionKey(url);

  Future<Subscription> addSubscription(String url,
      {List<String> mirrors = const []}) async {
    final key = subKey(url);
    final existing =
        subscriptions.where((s) => subKey(s.url) == key).toList();
    final ms = [...mirrors, ...DeepLinks.takeMirrors(url)];
    if (existing.isNotEmpty) {
      if (ms.isNotEmpty) {
        existing.first.mirrors = cleanMirrors(
            [...existing.first.mirrors, ...ms],
            except: existing.first.url);
      }
      await refresh(existing.first);
      return existing.first;
    }
    final sub = Subscription(
        id: newId(),
        url: url,
        title: titleFromUrl(url),
        mirrors: cleanMirrors(ms, except: url));
    final res = await _fetchSub(sub);
    subscriptions.add(res.meta);
    servers.addAll(res.servers);
    _applyAliases();
    // Небольшую подписку сразу проверяем — задержки видны без лишнего нажатия.
    if (res.servers.length <= 30) unawaited(pingMany(res.servers));
    if (selected == null || selectedId == null) {
      selectedId = res.servers.first.id;
    }
    _save();
    notifyListeners();
    return res.meta;
  }

  // ───────────── вход через бота («Войти через Discord/Telegram») ─────────────

  /// Когда последний раз сверяли ссылку с ботом (по id подписки).
  final _linkSyncedAt = <String, DateTime>{};

  /// Подписка, полученная из бота: добавляем (или находим уже добавленную)
  /// и запоминаем токен устройства для синхронизации ссылки.
  Future<Subscription> addLinkedSubscription(LinkKind kind, LinkResult r) async {
    // Уже привязанная к этому боту подписка — меняем ей ссылку, а не
    // заводим вторую (вход заново после переустановки бота и т.п.).
    final prev = subscriptions
        .where((x) => x.linkKind == kind.id && x.linkApi == r.api)
        .firstOrNull;
    if (prev != null && subKey(prev.url) != subKey(r.subUrl)) {
      final old = prev.linkToken;
      prev.url = r.subUrl;
      if (old != null && old != r.token) unawaited(AccountLink.unlink(r.api, old));
    }
    final sub = prev ?? await addSubscription(r.subUrl);
    sub
      ..linkKind = kind.id
      ..linkApi = r.api
      ..linkToken = r.token
      ..linkAccount = r.account.isEmpty ? null : r.account;
    if (r.name != null && sub.title == titleFromUrl(sub.url)) sub.title = r.name!;
    _linkSyncedAt[sub.id] = DateTime.now();
    if (prev != null) await refresh(prev);
    _save();
    notifyListeners();
    return sub;
  }

  /// Отвязать подписку от аккаунта: она остаётся, но ссылку больше не
  /// сверяет с ботом.
  Future<void> unlinkAccount(Subscription sub) async {
    final api = sub.linkApi, token = sub.linkToken;
    sub
      ..linkKind = null
      ..linkApi = null
      ..linkToken = null
      ..linkAccount = null;
    _save();
    notifyListeners();
    if (api != null && token != null) await AccountLink.unlink(api, token);
  }

  /// Перед обновлением привязанной подписки спрашиваем у бота актуальную
  /// ссылку (не чаще раза в 5 минут). Бот недоступен — обновляемся по
  /// прежней ссылке.
  Future<void> _syncLink(Subscription sub) async {
    final api = sub.linkApi, token = sub.linkToken;
    if (api == null || token == null) return;
    final last = _linkSyncedAt[sub.id];
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 5)) return;
    try {
      final r = await AccountLink.sync(api, token);
      if (!subscriptions.contains(sub) || sub.linkToken != token) return;
      _linkSyncedAt[sub.id] = DateTime.now();
      if (r.api != null) sub.linkApi = r.api;
      if (r.account != null && r.account!.isNotEmpty) sub.linkAccount = r.account;
      if (r.active && r.subUrl != null && subKey(r.subUrl!) != subKey(sub.url)) {
        sub.url = r.subUrl!;
      }
      _save();
    } on LinkRevoked {
      if (!subscriptions.contains(sub) || sub.linkToken != token) return;
      // Устройство отключили в боте (/nexus → «Отключить все»).
      final kind = LinkKindName.parse(sub.linkKind)?.title ?? '';
      sub
        ..linkKind = null
        ..linkApi = null
        ..linkToken = null
        ..linkAccount = null;
      _save();
      lastError = tr('«{0}»: это устройство отключено от аккаунта {1}. Подписка осталась, но новую ссылку Nexus сам не получит — войдите заново',
          [sub.title, kind]);
    } catch (_) {}
  }

  Future<void> refresh(Subscription sub, {bool silent = false}) async {
    // Уже обновляется (таймер, подключение, кнопка) — второй запрос не нужен.
    if (!subscriptions.contains(sub) || !refreshing.add(sub.id)) return;
    notifyListeners();
    try {
      await _syncLink(sub);
      if (!subscriptions.contains(sub)) return;
      final res = await _fetchSub(sub);
      if (!subscriptions.contains(sub)) return;
      // Сохраняем выбор сервера, если он остался в подписке.
      final sel = selected;
      final keepLink = sel?.subscriptionId == sub.id ? sel?.link : null;
      final keepName = sel?.subscriptionId == sub.id ? sel?.name : null;
      // Задержки сохраняем: адрес сервера тот же — замер ещё актуален.
      final oldPing = {
        for (final s in servers.where((s) => s.subscriptionId == sub.id))
          s.aliasKey: s.ping
      };
      for (final s in res.servers) {
        s.ping = oldPing[s.aliasKey];
      }
      servers.removeWhere((s) => s.subscriptionId == sub.id);
      servers.addAll(res.servers);
      _applyAliases();
      if (keepLink != null) {
        final match =
            res.servers.where((s) => _sameLink(s.link, keepLink)).firstOrNull ??
                res.servers.where((s) => s.name == keepName).firstOrNull ??
                res.servers.first;
        selectedId = match.id;
      }
      sub.error = null;
      _save();
    } catch (e) {
      if (!subscriptions.contains(sub)) return;
      sub.error = _msg(e);
      if (!silent) lastError = tr('Обновление «{0}»: {1}', [sub.title, _msg(e)]);
    } finally {
      refreshing.remove(sub.id);
      notifyListeners();
    }
  }

  Future<void> refreshAll({bool silent = false}) async {
    final snapshot = List.of(subscriptions);
    await Future.wait(snapshot.map((sub) => refresh(sub, silent: silent)));
  }

  void removeSubscription(Subscription sub) {
    if (selected?.subscriptionId == sub.id) _forgetTileConfig();
    // Удалили подписку из бота — отключаем и это устройство в боте.
    if (sub.linkApi != null && sub.linkToken != null) {
      unawaited(AccountLink.unlink(sub.linkApi!, sub.linkToken!));
    }
    subscriptions.removeWhere((s) => s.id == sub.id);
    servers.removeWhere((s) => s.subscriptionId == sub.id);
    if (!servers.any((s) => s.id == selectedId)) {
      selectedId = servers.isEmpty ? null : servers.first.id;
    }
    _save();
    notifyListeners();
  }

  /// Плитка и виджет не должны подключаться к удалённому серверу.
  void _forgetTileConfig() {
    if (!isDesktop) unawaited(AndroidSystem.saveTileConfig());
  }

  void removeServer(ServerProfile s) {
    if (selectedId == s.id) _forgetTileConfig();
    servers.removeWhere((x) => x.id == s.id);
    if (selectedId == s.id) {
      selectedId = servers.isEmpty ? null : servers.first.id;
    }
    _save();
    notifyListeners();
  }

  void setMirrors(Subscription sub, List<String> mirrors) {
    sub.mirrors = cleanMirrors(mirrors, except: sub.url);
    _save();
    notifyListeners();
  }

  void renameSubscription(Subscription sub, String title) {
    sub.title = title.trim().isEmpty ? sub.title : title.trim();
    _save();
    notifyListeners();
  }

  Future<void> resetAll() async {
    if (state != ConnState.disconnected) await disconnect();
    subscriptions.clear();
    servers.clear();
    selectedId = null;
    // Незаконченная запись не должна вернуть ключи после очистки.
    await _saveChain;
    await _prefs.clear();
    settings = AppSettings();
    locked = false;
    pinGuard
      ..fails = 0
      ..blockedUntil = null;
    unawaited(_prefs.remove('pinState'));
    traffic.clear();
    await core.forgetSaved();
    if (!isDesktop) {
      unawaited(AndroidSystem.saveTileConfig());
      unawaited(AndroidSystem.scheduleExpiry(const []));
      _expirySig = '';
    }
    notifyListeners();
  }

  /// Окно свёрнуто/скрыто в трей — ядру можно реже опрашивать статистику.
  void setWindowVisible(bool v) {
    if (windowVisible == v) return;
    windowVisible = v;
    core.setForeground(v);
    // Вернулись в Nexus больше чем через минуту — снова спрашиваем PIN.
    if (!v) {
      _hiddenAt = DateTime.now();
    } else if (pinEnabled &&
        _hiddenAt != null &&
        DateTime.now().difference(_hiddenAt!) > const Duration(minutes: 1)) {
      locked = true;
      notifyListeners();
    }
  }

  /// Android TV: управление пультом, нет камеры и буфера обмена —
  /// подписку добавляют с телефона по QR-коду.
  bool isTv = false;

  /// iPhone и iPad: только режим VPN, без функций Android.
  bool get isIos => debugIos ?? Platform.isIOS;
  bool? debugIos;

  // ─────────────────── PIN-код ───────────────────

  bool get pinEnabled => settings.pinHash != null;

  /// Интерфейс закрыт экраном PIN-кода.
  bool locked = false;
  DateTime? _hiddenAt;
  late final PinGuard pinGuard = PinGuard(
    read: () => _prefs.getString('pinState'),
    write: (v) => unawaited(_prefs.setString('pinState', v)),
  );
  int get pinFails => pinGuard.fails;
  DateTime? get pinBlockedUntil => pinGuard.blockedUntil;

  /// Проверяет PIN; при успехе снимает блокировку.
  Future<bool> unlock(String pin) async {
    final h = settings.pinHash;
    if (h == null) {
      locked = false;
      notifyListeners();
      return true;
    }
    final ok = await pinGuard.attempt(pin, h);
    if (ok) locked = false;
    notifyListeners();
    return ok;
  }

  // ─────────────────── горячая клавиша (Windows) ───────────────────

  /// false — Ctrl+Alt+N уже занята другой программой.
  bool hotkeyOk = true;

  Future<void> applyHotkey() async {
    if (!isDesktop) return;
    if (settings.hotkey) {
      hotkeyOk = await Hotkey.register(() => unawaited(toggle()));
    } else {
      hotkeyOk = true;
      await Hotkey.unregister();
    }
    notifyListeners();
  }

  /// Задать PIN (null — выключить вход по PIN-коду).
  Future<void> setPin(String? pin) async {
    final h = pin == null ? null : await Pin.hash(pin);
    pinGuard.reset();
    updateSettings((s) => s.pinHash = h);
    _save(); // отпечаток PIN — в зашифрованный блок подписок
    if (!isDesktop) unawaited(AndroidSystem.hideInRecents(h != null));
  }

  void clearError() {
    lastError = null;
    notifyListeners();
  }

  static String _fmtDuration(Duration d) {
    if (d.inHours > 0) return tr('{0} ч {1} мин', [d.inHours, d.inMinutes % 60]);
    if (d.inMinutes > 0) return tr('{0} мин', [d.inMinutes]);
    return tr('{0} с', [d.inSeconds]);
  }

  static String _fmtBytes(int b) {
    final u = [tr('Б'), tr('КБ'), tr('МБ'), tr('ГБ'), tr('ТБ')];
    var v = b.toDouble();
    var i = 0;
    while (v >= 1024 && i < u.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v < 10 && i > 0 ? v.toStringAsFixed(1) : v.round()} ${u[i]}';
  }

  String _msg(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  @override
  void dispose() {
    _stSub?.cancel();
    _statsSub?.cancel();
    traffic.save();
    _subTimer?.cancel();
    _syncTimer?.cancel();
    _syncPull?.cancel();
    _updTimer?.cancel();
    _retryTimer?.cancel();
    _connectGuard?.cancel();
    _notifyTimer?.cancel();
    _bookSave?.cancel();
    _startPing?.cancel();
    _stopHealth();
    core.dispose();
    super.dispose();
  }
}
